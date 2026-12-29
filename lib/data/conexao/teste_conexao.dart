import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors.dart';
import '../supabase/lista_conta_api.dart';
import 'medidas.dart';

/// Há um player em tela cheia aberto? O teste disputaria a internet com ele.
class ReproducaoAberta {
  ReproducaoAberta._();
  static int _n = 0;
  static void abriu() => _n++;
  static void fechou() => _n = max(0, _n - 1);
  static bool get sim => _n > 0;
}

enum EtapaTeste { preparando, latencia, download, upload, terminando }

/// Teste de velocidade manual (APP-15, contrato §9.3): latência com requisições
/// HTTP pequenas, download do arquivo fixo e envio direto ao armazenamento.
class TesteConexao {
  TesteConexao(
    this._painel, {
    this.urlPing = '$urlPainel/api/conexao/ping',
    this.exigirHttps = true,
    this.shaEsperado = _sha,
    this.limiteDownload = const Duration(seconds: 60),
    this.limiteUpload = const Duration(seconds: 45),
    Future<String> Function()? tipoRede,
  }) : _tipoRede = tipoRede ?? tipoDaRede;

  final ClientePainel _painel;
  final String urlPing;
  final bool exigirHttps;
  final String shaEsperado;
  final Duration limiteDownload;
  final Duration limiteUpload;
  final Future<String> Function() _tipoRede;

  static const _sha = '18876b1e865e4e081559515637550aabda02144e1daa17b33d237b2c8ba42450';
  static const bytesDownload = 10485760;

  /// Menor que o máximo (10 MB) para gastar menos em rede móvel.
  static const bytesUpload = 4 * 1024 * 1024;
  static const _pings = 25;

  /// Aviso mostrado antes de começar.
  static int get megasGastos => ((bytesDownload + bytesUpload) / (1024 * 1024)).ceil() + 1;

  final _clientes = <HttpClient>{};
  final _cancelar = CancelToken();
  bool get _parado => _cancelar.isCancelled;

  /// Para tudo na hora (saiu da tela ou abriu um conteúdo).
  void cancelar() {
    if (!_parado) _cancelar.cancel();
    for (final c in _clientes) {
      c.close(force: true);
    }
  }

  HttpClient _cliente() {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    _clientes.add(c);
    return c;
  }

  /// `null` se foi cancelado.
  Future<ResultadoConexao?> executar({void Function(EtapaTeste etapa, double? fracao)? aoAndar}) async {
    if (ReproducaoAberta.sim) throw const AppException('Pare a reprodução antes de testar a conexão.');
    try {
      return await _executar(aoAndar ?? (_, _) {});
    } catch (e) {
      if (_parado) return null;
      rethrow;
    } finally {
      for (final c in _clientes) {
        c.close(force: true);
      }
    }
  }

  Future<ResultadoConexao?> _executar(void Function(EtapaTeste, double?) andar) async {
    andar(EtapaTeste.preparando, null);
    final rede = await _tipoRede();
    final Map<String, dynamic> plano;
    try {
      final r = await _painel.chamar('GET', '/api/conexao/teste', cancelar: _cancelar);
      if (r.status != 200) throw _erro(r.status, r.corpo);
      plano = r.corpo;
    } on ErroPainel catch (e) {
      if (e.codigo != 'sem_internet') rethrow;
      // Nem o painel nem a requisição pequena respondem: sem conexão.
      if (await _ping(_cliente()) != null) rethrow;
      return ResultadoConexao(medidoEm: DateTime.now(), tipoRede: rede, semConexao: true, requisicoes: 1, falhas: 1);
    }

    final latencias = <double>[];
    var pedidos = 0;
    var falhas = 0;
    final cliPing = _cliente();
    await _ping(cliPing); // a primeira abre a conexão (DNS e TLS) e não conta
    for (var i = 0; i < _pings && !_parado; i++) {
      andar(EtapaTeste.latencia, i / _pings);
      pedidos++;
      final ms = await _ping(cliPing);
      ms == null ? falhas++ : latencias.add(ms);
    }
    if (_parado) return null;

    // Download com a latência medida ao mesmo tempo.
    andar(EtapaTeste.download, 0);
    final emCarga = <double>[];
    var baixando = true;
    final sonda = () async {
      while (baixando && !_parado) {
        pedidos++;
        final ms = await _ping(cliPing);
        ms == null ? falhas++ : emCarga.add(ms);
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }();
    final double? download;
    try {
      download = await _baixar(_url(plano['download']), (f) => andar(EtapaTeste.download, f));
    } finally {
      baixando = false;
    }
    await sonda;
    if (_parado) return null;

    andar(EtapaTeste.upload, null);
    final up = plano['upload'];
    final id = up is Map ? up['id']?.toString() : null;
    double? upload;
    try {
      final maximo = up is Map && up['bytes_max'] is num ? (up['bytes_max'] as num).toInt() : 0;
      upload = await _enviar(_url(up), min(bytesUpload, maximo));
    } finally {
      // Apaga o arquivo enviado, mesmo com erro ou cancelamento.
      if (id != null) await _concluir(id);
    }
    if (_parado) return null;
    andar(EtapaTeste.terminando, 1);
    return ResultadoConexao(
      medidoEm: DateTime.now(),
      downloadMbps: download,
      uploadMbps: upload,
      latenciaMs: latencias.isEmpty ? null : mediana(latencias),
      jitterMs: latencias.length < 2 ? null : variacao(latencias),
      latenciaCargaMs: emCarga.isEmpty ? null : mediana(emCarga),
      requisicoes: pedidos,
      falhas: falhas,
      tipoRede: rede,
    );
  }

  Uri? _url(Object? parte) {
    final u = parte is Map ? Uri.tryParse(parte['url']?.toString() ?? '') : null;
    return u == null || u.host.isEmpty || (exigirHttps && u.scheme != 'https') ? null : u;
  }

  /// Tempo de uma requisição pequena, em ms; `null` = sem resposta.
  Future<double?> _ping(HttpClient c) async {
    final t = Stopwatch()..start();
    try {
      final r = await () async {
        final req = await c.headUrl(Uri.parse(urlPing));
        req.followRedirects = false;
        final r = await req.close();
        await r.drain<void>();
        return r;
      }().timeout(const Duration(seconds: 5));
      return r.statusCode == 204 ? t.elapsedMicroseconds / 1000 : null;
    } catch (_) {
      return null;
    }
  }

  /// Baixa o arquivo do teste. Conexão lenta: para no limite de tempo e usa o
  /// que chegou. `null` se falhou ou se o arquivo não é o esperado.
  Future<double?> _baixar(Uri? url, void Function(double) fracao) async {
    if (url == null) return null;
    final c = _cliente();
    final dados = BytesBuilder(copy: false);
    final t = Stopwatch();
    try {
      final req = await c.getUrl(url);
      req.followRedirects = false;
      req.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      final r = await req.close().timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) return null;
      t.start();
      await for (final p in r.timeout(const Duration(seconds: 15))) {
        dados.add(p);
        if (dados.length > bytesDownload) return null; // não é o arquivo do teste
        fracao(dados.length / bytesDownload);
        if (t.elapsed >= limiteDownload) break;
      }
      t.stop();
    } catch (_) {
      return null;
    } finally {
      c.close(force: true);
    }
    final total = dados.length;
    final completo = t.elapsed < limiteDownload;
    if (completo) {
      // Página de portal, proxy ou arquivo cortado não vale como medida.
      if (!await _confere(dados.takeBytes(), shaEsperado)) return null;
    }
    return total == 0 ? null : mbps(total, t.elapsed);
  }

  static Future<bool> _confere(Uint8List bytes, String sha) =>
      Isolate.run(() => sha256.convert(bytes).toString() == sha);

  Future<double?> _enviar(Uri? url, int bytes) async {
    if (url == null || bytes <= 0) return null;
    final sorteio = Random();
    final bloco = Uint8List.fromList(List.generate(64 * 1024, (_) => sorteio.nextInt(256)));
    final c = _cliente();
    try {
      return await () async {
        final req = await c.putUrl(url);
        req.followRedirects = false;
        req.contentLength = bytes;
        final t = Stopwatch()..start();
        await req.addStream(() async* {
          for (var faltam = bytes; faltam > 0; faltam -= bloco.length) {
            yield faltam >= bloco.length ? bloco : Uint8List.sublistView(bloco, 0, faltam);
          }
        }());
        final r = await req.close();
        await r.drain<void>();
        return r.statusCode >= 200 && r.statusCode < 300 ? mbps(bytes, t.elapsed) : null;
      }().timeout(limiteUpload);
    } catch (_) {
      return null;
    } finally {
      c.close(force: true);
    }
  }

  Future<void> _concluir(String id) async {
    try {
      await _painel.chamar('POST', '/api/conexao/teste/concluir', corpo: {'id': id});
    } catch (_) {
      // O que não for concluído é apagado pelo servidor em 1 dia.
    }
  }

  static ErroPainel _erro(int status, Map<String, dynamic> corpo) {
    final codigo = corpo['erro']?.toString();
    return switch (codigo) {
      'muitos_testes' => ErroPainel(codigo!, 'Você já fez vários testes nesta hora. Tente de novo mais tarde.'),
      'sem_login' => ErroPainel(codigo!, 'Sua sessão terminou. Entre na conta de novo.'),
      _ => status == 401
          ? const ErroPainel('sem_login', 'Sua sessão terminou. Entre na conta de novo.')
          : const ErroPainel('indisponivel', 'O teste não está disponível agora. Tente de novo em alguns minutos.'),
    };
  }
}

/// `wifi`, `cabo`, `dados_moveis` ou `desconhecido`. O nome da rede nunca é lido.
Future<String> tipoDaRede() async {
  try {
    final r = await Connectivity().checkConnectivity().timeout(const Duration(seconds: 2));
    if (r.contains(ConnectivityResult.ethernet)) return 'cabo';
    if (r.contains(ConnectivityResult.wifi)) return 'wifi';
    if (r.contains(ConnectivityResult.mobile)) return 'dados_moveis';
  } catch (_) {}
  return 'desconhecido';
}

final testeConexaoProvider = Provider<TesteConexao Function()>(
  (ref) => () => TesteConexao(ref.read(clientePainelProvider)),
);
