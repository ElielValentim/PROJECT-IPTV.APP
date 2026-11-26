import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Camada HTTP das listas IPTV, em Dart puro (sem Flutter), para ser usada
/// pelo app e pelo script `tool/diagnostico_lista.dart`.
///
/// Segue o que os players profissionais fazem:
/// - redirecionamentos seguidos à mão (mantendo o User-Agent);
/// - corpo lido como bytes, sem confiar no Content-Type;
/// - timeout de inatividade (não de tempo total) para respostas grandes;
/// - no máximo 2 requisições ao mesmo painel ao mesmo tempo (anti-flood).

/// User-Agents testados, em ordem, quando o painel recusa o primeiro.
class UserAgents {
  static const smarters = 'IPTVSmartersPro';
  static const okhttp = 'okhttp/4.12.0';
  static const vlc = 'VLC/3.0.21 LibVLC/3.0.21';
  static const chromeAndroid =
      'Mozilla/5.0 (Linux; Android 13; K) AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/124.0.0.0 Mobile Safari/537.36';

  /// Valor especial: requisição sem cabeçalho User-Agent.
  static const semUa = '';

  static String app(String versao) => 'VNEXUS TV/$versao';

  /// Ordem de tentativa: [configurado] → app → Smarters → okhttp → VLC → Chrome → sem UA.
  static List<String> ordem({required String versaoApp, String? configurado}) {
    final r = <String>[];
    void add(String? s) {
      if (s == null) return;
      final v = s.trim();
      if (!r.contains(v)) r.add(v);
    }

    if (configurado != null && configurado.trim().isNotEmpty) add(configurado);
    add(app(versaoApp));
    add(smarters);
    add(okhttp);
    add(vlc);
    add(chromeAndroid);
    add(semUa);
    return r;
  }

  static String rotulo(String ua) => ua.isEmpty ? 'sem User-Agent' : ua;
}

/// Um passo da cadeia de redirecionamentos.
class PassoRedirecionamento {
  const PassoRedirecionamento(this.status, this.de, this.para);
  final int status;
  final Uri de;
  final Uri para;
}

/// Resposta completa (bytes já descompactados quando vier gzip).
class RespostaHttp {
  RespostaHttp({
    required this.status,
    required this.urlFinal,
    required this.redirecionamentos,
    required this.cabecalhos,
    required this.bytes,
    required this.tempo,
    this.arquivo,
    this.incompleta = false,
    this.erroLeitura,
  });

  final int status;
  final Uri urlFinal;
  final List<PassoRedirecionamento> redirecionamentos;
  final Map<String, String> cabecalhos;

  /// Corpo em memória (vazio quando gravado em [arquivo]).
  final List<int> bytes;
  final Duration tempo;

  /// Caminho do arquivo quando a resposta foi gravada em disco.
  final String? arquivo;

  /// A conexão caiu antes do fim (o que veio está em [bytes]/[arquivo]).
  final bool incompleta;
  final Object? erroLeitura;

  String? cabecalho(String nome) => cabecalhos[nome.toLowerCase()];
  String get contentType => cabecalho('content-type') ?? '';
  int get tamanho => arquivo != null ? File(arquivo!).lengthSync() : bytes.length;

  String get texto => decodificarTexto(bytes);
}

/// Falha de rede já classificada (sem URL, que pode conter usuário e senha).
class FalhaRede implements Exception {
  const FalhaRede(this.tipo, this.detalhe);
  final TipoFalhaRede tipo;
  final String detalhe;

  @override
  String toString() => '${tipo.name}: $detalhe';
}

enum TipoFalhaRede { dns, recusada, timeout, tls, quedaConexao, redirecionamentos, outra }

/// Converte bytes em texto: gzip sem cabeçalho, UTF-8 tolerante, sem BOM.
String decodificarTexto(List<int> bytes) {
  var b = bytes;
  if (b.length >= 2 && b[0] == 0x1f && b[1] == 0x8b) {
    try {
      b = gzip.decode(b);
    } catch (_) {}
  }
  var s = utf8.decode(b, allowMalformed: true);
  if (s.startsWith('﻿')) s = s.substring(1);
  return s;
}

/// Limita requisições simultâneas por servidor (painéis XUI banem por flood).
class _Semaforo {
  _Semaforo(this.max);
  final int max;
  int _ativos = 0;
  final _fila = <Completer<void>>[];

  Future<T> rodar<T>(Future<T> Function() f) async {
    if (_ativos >= max) {
      final c = Completer<void>();
      _fila.add(c);
      await c.future;
    }
    _ativos++;
    try {
      return await f();
    } finally {
      _ativos--;
      if (_fila.isNotEmpty) _fila.removeAt(0).complete();
    }
  }
}

class ClienteHttpLista {
  ClienteHttpLista({
    this.timeoutConexao = const Duration(seconds: 15),
    HttpClient Function()? fabrica,
  }) : _fabrica = fabrica ?? HttpClient.new;

  final Duration timeoutConexao;
  final HttpClient Function() _fabrica;

  static final _semaforos = <String, _Semaforo>{};

  /// GET com redirecionamentos manuais (até [maxRedirecionamentos]).
  ///
  /// [timeoutResposta]: espera máxima pelos cabeçalhos da resposta.
  /// [timeoutInatividade]: tempo máximo sem receber bytes do corpo.
  /// [destino]: grava o corpo em arquivo (respostas grandes).
  /// [inicioRange]: continua um download a partir deste byte (se o servidor aceitar).
  Future<RespostaHttp> get(
    Uri url, {
    String? userAgent,
    Map<String, String> cabecalhos = const {},
    Duration timeoutResposta = const Duration(seconds: 30),
    Duration timeoutInatividade = const Duration(seconds: 60),
    int maxRedirecionamentos = 5,
    String? destino,
    int inicioRange = 0,
    int? maxBytes,
    void Function(int recebidos, int total)? progresso,
  }) {
    final chave = '${url.host}:${url.port}';
    final sem = _semaforos.putIfAbsent(chave, () => _Semaforo(2));
    return sem.rodar(
      () => _get(
        url,
        userAgent: userAgent,
        cabecalhos: cabecalhos,
        timeoutResposta: timeoutResposta,
        timeoutInatividade: timeoutInatividade,
        maxRedirecionamentos: maxRedirecionamentos,
        destino: destino,
        inicioRange: inicioRange,
        maxBytes: maxBytes,
        progresso: progresso,
      ),
    );
  }

  Future<RespostaHttp> _get(
    Uri url, {
    String? userAgent,
    required Map<String, String> cabecalhos,
    required Duration timeoutResposta,
    required Duration timeoutInatividade,
    required int maxRedirecionamentos,
    String? destino,
    int inicioRange = 0,
    int? maxBytes,
    void Function(int recebidos, int total)? progresso,
  }) async {
    final relogio = Stopwatch()..start();
    final cliente = _fabrica()
      ..connectionTimeout = timeoutConexao
      ..autoUncompress = true
      ..idleTimeout = const Duration(seconds: 15)
      ..userAgent = null;
    final passos = <PassoRedirecionamento>[];
    var atual = url;
    try {
      for (var i = 0; ; i++) {
        final HttpClientResponse resp;
        try {
          final req = await cliente.getUrl(atual).timeout(timeoutConexao + const Duration(seconds: 2));
          req.followRedirects = false;
          req.persistentConnection = true;
          if (userAgent != null && userAgent.isNotEmpty) {
            req.headers.set(HttpHeaders.userAgentHeader, userAgent);
          } else {
            req.headers.removeAll(HttpHeaders.userAgentHeader);
          }
          req.headers.set(HttpHeaders.acceptHeader, '*/*');
          req.headers.set(HttpHeaders.acceptEncodingHeader, 'gzip');
          req.headers.set(HttpHeaders.connectionHeader, 'keep-alive');
          if (inicioRange > 0) req.headers.set(HttpHeaders.rangeHeader, 'bytes=$inicioRange-');
          cabecalhos.forEach(req.headers.set);
          resp = await req.close().timeout(timeoutResposta);
        } on TimeoutException {
          throw const FalhaRede(TipoFalhaRede.timeout, 'sem resposta do servidor no tempo limite');
        }

        if (resp.isRedirect || (resp.statusCode >= 300 && resp.statusCode < 400)) {
          final loc = resp.headers.value(HttpHeaders.locationHeader);
          await resp.drain<void>().catchError((_) {});
          if (loc == null || loc.isEmpty) {
            return _montar(resp, atual, passos, const [], relogio);
          }
          final prox = atual.resolve(loc);
          passos.add(PassoRedirecionamento(resp.statusCode, atual, prox));
          if (i + 1 > maxRedirecionamentos) {
            throw const FalhaRede(TipoFalhaRede.redirecionamentos, 'redirecionamentos demais');
          }
          atual = prox;
          continue;
        }

        final total = resp.contentLength;
        var recebidos = 0;
        IOSink? sink;
        final buffer = BytesBuilder(copy: false);
        if (destino != null) {
          sink = File(destino).openWrite(
            mode: inicioRange > 0 && resp.statusCode == 206 ? FileMode.append : FileMode.write,
          );
        }
        Object? erroLeitura;
        var incompleta = false;
        try {
          await for (final pedaco in resp.timeout(timeoutInatividade)) {
            recebidos += pedaco.length;
            if (sink != null) {
              sink.add(pedaco);
            } else {
              buffer.add(pedaco);
            }
            progresso?.call(recebidos, total);
            if (maxBytes != null && recebidos >= maxBytes) break;
          }
        } on TimeoutException catch (e) {
          erroLeitura = e;
          incompleta = true;
        } on HttpException catch (e) {
          erroLeitura = e;
          incompleta = true;
        } on SocketException catch (e) {
          erroLeitura = e;
          incompleta = true;
        } finally {
          await sink?.flush();
          await sink?.close();
        }
        // Content-Length informado e não atingido = veio cortado.
        if (!incompleta && maxBytes == null && total > 0 && recebidos < total && resp.compressionState != HttpClientResponseCompressionState.decompressed) {
          incompleta = true;
        }
        return _montar(
          resp,
          atual,
          passos,
          buffer.takeBytes(),
          relogio,
          arquivo: destino,
          incompleta: incompleta,
          erroLeitura: erroLeitura,
        );
      }
    } on FalhaRede {
      rethrow;
    } on SocketException catch (e) {
      throw classificarSocket(e);
    } on HandshakeException catch (e) {
      throw FalhaRede(TipoFalhaRede.tls, e.message);
    } on TlsException catch (e) {
      throw FalhaRede(TipoFalhaRede.tls, e.message);
    } on HttpException catch (e) {
      throw FalhaRede(TipoFalhaRede.quedaConexao, e.message);
    } finally {
      cliente.close(force: true);
    }
  }

  RespostaHttp _montar(
    HttpClientResponse resp,
    Uri url,
    List<PassoRedirecionamento> passos,
    List<int> bytes,
    Stopwatch relogio, {
    String? arquivo,
    bool incompleta = false,
    Object? erroLeitura,
  }) {
    final cab = <String, String>{};
    resp.headers.forEach((k, v) => cab[k.toLowerCase()] = v.join(', '));
    return RespostaHttp(
      status: resp.statusCode,
      urlFinal: url,
      redirecionamentos: List.unmodifiable(passos),
      cabecalhos: cab,
      bytes: bytes,
      tempo: relogio.elapsed,
      arquivo: arquivo,
      incompleta: incompleta,
      erroLeitura: erroLeitura,
    );
  }

  static FalhaRede classificarSocket(SocketException e) {
    final m = '${e.message} ${e.osError?.message ?? ''}'.toLowerCase();
    final cod = e.osError?.errorCode;
    if (m.contains('failed host lookup') || m.contains('no address associated') ||
        m.contains('nodename nor servname') || m.contains('name or service not known') ||
        cod == 11001 || cod == 7) {
      return FalhaRede(TipoFalhaRede.dns, e.osError?.message ?? e.message);
    }
    if (m.contains('refused') || m.contains('recusou') || cod == 111 || cod == 10061 || cod == 1225) {
      return FalhaRede(TipoFalhaRede.recusada, e.osError?.message ?? e.message);
    }
    if (m.contains('timed out') || cod == 110 || cod == 10060 || cod == 121) {
      return FalhaRede(TipoFalhaRede.timeout, e.osError?.message ?? e.message);
    }
    if (m.contains('reset') || m.contains('closed') || m.contains('broken pipe')) {
      return FalhaRede(TipoFalhaRede.quedaConexao, e.osError?.message ?? e.message);
    }
    return FalhaRede(TipoFalhaRede.outra, e.osError?.message ?? e.message);
  }
}
