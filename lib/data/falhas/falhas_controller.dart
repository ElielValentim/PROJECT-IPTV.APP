import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/device/device_profile.dart';
import '../../core/versao.dart';
import '../../features/player/item_reproducao.dart';
import '../atualizacao/versao_publicada.dart';
import '../local/armazenamento_seguro.dart';
import '../supabase/acesso_controller.dart';
import '../supabase/auth_repository.dart';
import 'classificacao_falha.dart';
import 'fila_falhas.dart';
import 'sonda_falha.dart';

/// Nome da RPC do pedido nº 3 (painel). Enquanto não existir, tudo fica na fila.
const rpcRegistrarFalha = 'registrar_falha_reproducao';

class _ArmazemArquivo implements ArmazemFalhas {
  Future<File> _arquivo() async => File('${(await getApplicationSupportDirectory()).path}/falhas_reproducao.json');
  @override
  Future<String?> ler() async {
    final f = await _arquivo();
    return await f.exists() ? f.readAsString() : null;
  }

  @override
  Future<void> gravar(String conteudo) async => (await _arquivo()).writeAsString(conteudo, flush: true);
}

final falhasProvider = Provider<FalhasController>((ref) {
  final c = FalhasController(ref);
  ref.onDispose(c.dispose);
  return c;
});

/// Registro de falhas de reprodução (fora do protótipo, decisão do Eliel de
/// 10/12/2026). Só registra quando falha; nada aparece para o cliente; nunca
/// trava a tela. Envia ao abrir o app, ao voltar a rede e a cada 15 min.
class FalhasController {
  FalhasController(this._ref) {
    _iniciar();
  }

  final Ref _ref;
  final fila = FilaFalhas(_ArmazemArquivo());
  final _sonda = SondaFalha();
  Timer? _periodico;
  StreamSubscription<List<ConnectivityResult>>? _rede;
  bool _enviando = false;
  String? _versaoAndroid;

  void _iniciar() {
    if (kIsWeb) return;
    unawaited(enviar());
    _periodico = Timer.periodic(const Duration(minutes: 15), (_) => enviar());
    try {
      _rede = Connectivity().onConnectivityChanged.listen((r) {
        if (r.any((c) => c != ConnectivityResult.none)) enviar();
      });
    } catch (_) {}
  }

  void dispose() {
    _periodico?.cancel();
    _rede?.cancel();
  }

  DateTime _agora() {
    try {
      return _ref.read(acessoProvider.notifier).horaServidorEstimada();
    } catch (_) {
      return DateTime.now().toUtc();
    }
  }

  /// Chamado pelo player quando desiste. Roda em segundo plano.
  void registrar({
    required ItemReproducao item,
    required String url,
    required Map<String, String> cabecalhos,
    required int tentativas,
    required String textoPlayer,
    required bool travou,
    int? travamentos,
    int? tempoParadoMs,
    String? codecVideo,
    String? codecAudio,
  }) {
    unawaited(_registrar(
      item: item,
      url: url,
      cabecalhos: cabecalhos,
      tentativas: tentativas,
      textoPlayer: textoPlayer,
      travou: travou,
      travamentos: travamentos,
      tempoParadoMs: tempoParadoMs,
      codecVideo: codecVideo,
      codecAudio: codecAudio,
    ));
  }

  Future<void> _registrar({
    required ItemReproducao item,
    required String url,
    required Map<String, String> cabecalhos,
    required int tentativas,
    required String textoPlayer,
    required bool travou,
    int? travamentos,
    int? tempoParadoMs,
    String? codecVideo,
    String? codecAudio,
  }) async {
    try {
      final sinais = await _sonda.sondar(url: url, cabecalhos: cabecalhos, textoPlayer: textoPlayer, travou: travou);
      final c = classificarFalha(sinais);
      final u = Uri.tryParse(url);
      final segredos = [if (u != null) u.host, ...?u?.pathSegments.where((p) => p.isNotEmpty)]
        ..removeWhere((s) => RegExp(r'^\d+(\.\w+)?$').hasMatch(s) || const {'movie', 'series', 'live'}.contains(s));
      final detalhe = mascararDetalhe(
        [
          if (sinais.httpStatus != null) 'HTTP ${sinais.httpStatus}',
          if (sinais.erroRede != null) 'rede: ${sinais.erroRede!.name}',
          if (sinais.neutraOk == false) 'checagem neutra falhou',
          if (textoPlayer.isNotEmpty) textoPlayer,
        ].join(' · '),
        segredos: segredos,
      );
      final perfil = _ref.read(deviceProfileProvider);
      final r = RegistroFalha(
        ocorridoEm: _agora(),
        categoria: c.categoria,
        codigo: c.codigo,
        detalhe: detalhe,
        tipoConteudo: switch (item.tipo) {
          TipoReproducao.filme => 'filme',
          TipoReproducao.episodio => 'serie',
          TipoReproducao.canal => 'canal',
        },
        titulo: item.titulo,
        conteudoId: item.id,
        extensao: _extensao(url),
        codecVideo: codecVideo,
        codecAudio: codecAudio,
        tentativas: tentativas,
        versaoApp: AppVersao.versao,
        buildApp: int.tryParse(AppVersao.build),
        plataforma: plataformaDaApi(perfil.plataforma),
        modeloAparelho: '${perfil.marca} ${perfil.modelo}'.trim(),
        versaoAndroid: await _android(),
        deviceId: await _ref.read(deviceIdProvider.future),
        causaProvavel: causaProvavel(c),
        travamentos: travamentos,
        tempoParadoMs: tempoParadoMs,
      );
      await fila.adicionar(r);
      debugPrint('Falha de reprodução registrada: ${c.categoria.name}/${c.codigo} (${r.tipoConteudo} ${r.conteudoId})');
      await enviar();
    } catch (e) {
      debugPrint('Falha de reprodução: não registrou (${e.runtimeType})');
    }
  }

  static String? _extensao(String url) {
    final ultimo = Uri.tryParse(url)?.pathSegments.lastOrNull ?? '';
    final i = ultimo.lastIndexOf('.');
    return i > 0 && ultimo.length - i <= 6 ? ultimo.substring(i + 1).toLowerCase() : null;
  }

  Future<String> _android() async {
    if (_versaoAndroid != null) return _versaoAndroid!;
    try {
      if (Platform.isAndroid) {
        final a = await DeviceInfoPlugin().androidInfo;
        return _versaoAndroid = '${a.version.release} (SDK ${a.version.sdkInt})';
      }
      // Windows: a versão do sistema vai no mesmo campo (`versao_android`).
      if (Platform.isWindows) {
        final w = await DeviceInfoPlugin().windowsInfo;
        return _versaoAndroid = DeviceProfile.versaoWindows(
          produto: w.productName,
          versaoExibida: w.displayVersion,
          build: w.buildNumber,
        );
      }
    } catch (_) {}
    return _versaoAndroid = '';
  }

  /// Envia o que estiver pendente. Sem sessão, sem rede ou sem a RPC no banco: fica para depois.
  Future<void> enviar() async {
    if (_enviando) return;
    _enviando = true;
    try {
      final sb = _ref.read(supabaseProvider);
      // Lote de até 50; a resposta `{ok, guardados, juntados, descartados}` decide se sai da fila.
      final n = await fila.enviar((lote) async {
        if (sb == null || sb.auth.currentSession == null) throw const RpcIndisponivel('sem sessão');
        final r = await sb.rpc<dynamic>(rpcRegistrarFalha, params: {'dados': lote}).timeout(const Duration(seconds: 15));
        if (r is Map) debugPrint('Falhas de reprodução: lote de ${lote.length} → guardados ${r['guardados']}, juntados ${r['juntados']}, descartados ${r['descartados']}');
        return r;
      }, agora: _agora());
      if (n > 0) debugPrint('Falhas de reprodução enviadas: $n');
    } catch (_) {
      // Nunca incomoda o cliente por causa do envio.
    } finally {
      _enviando = false;
    }
  }
}
