import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/device/device_profile.dart';
import '../../core/versao.dart';
import '../local/preferences.dart';
import 'instalador_windows.dart';
import 'versao_publicada.dart';

/// Texto exato quando o APK baixado não confere (tamanho/sha256) ou falhou.
const msgFalhaDownload = 'Não foi possível baixar a atualização. Tente de novo.';

class EstadoAtualizacao {
  const EstadoAtualizacao({
    this.tipo = TipoAtualizacao.nada,
    this.publicada,
    this.baixando = false,
    this.progresso,
    this.erro,
    this.precisaPermissao = false,
  });

  final TipoAtualizacao tipo;
  final VersaoPublicada? publicada;
  final bool baixando;

  /// 0–1 durante o download (`null` = tamanho desconhecido).
  final double? progresso;
  final String? erro;

  /// "Instalar apps desconhecidos" desligado: a pessoa foi levada à tela do sistema.
  final bool precisaPermissao;

  EstadoAtualizacao copyWith({
    TipoAtualizacao? tipo,
    bool? baixando,
    double? progresso,
    String? erro,
    bool limparErro = false,
    bool? precisaPermissao,
  }) => EstadoAtualizacao(
    tipo: tipo ?? this.tipo,
    publicada: publicada,
    baixando: baixando ?? this.baixando,
    progresso: progresso ?? this.progresso,
    erro: limparErro ? null : (erro ?? this.erro),
    precisaPermissao: precisaPermissao ?? this.precisaPermissao,
  );
}

/// Canal nativo do instalador (`MainActivity.kt`): FileProvider + intent.
class Instalador {
  static const _canal = MethodChannel('br.com.vnexustv/instalador');

  /// `ok` | `permissao` (instalar apps desconhecidos desligado) | `erro`.
  static Future<String> instalar(String caminho) async {
    try {
      return await _canal.invokeMethod<String>('instalar', {'caminho': caminho}) ?? 'erro';
    } catch (_) {
      return 'erro';
    }
  }

  static Future<void> abrirPermissao() async {
    try {
      await _canal.invokeMethod<void>('abrirPermissao');
    } catch (_) {}
  }
}

/// Verifica a versão publicada no painel ao abrir e ao voltar para a frente
/// (no máximo a cada 30 min), baixa o APK pelo `link`, confere e instala.
class AtualizacaoController extends Notifier<EstadoAtualizacao> with WidgetsBindingObserver {
  static const _chaveDispensado = 'atualizacao.build_dispensado';
  static const _intervalo = Duration(minutes: 30);
  static const _limite = Duration(seconds: 10);
  static String get _arquivo => Platform.isWindows ? 'vnexus-tv-atualizacao.exe' : 'vnexus-tv-atualizacao.apk';

  DateTime? _ultima;
  bool _verificando = false;
  CancelToken? _cancelar;

  @override
  EstadoAtualizacao build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() {
      WidgetsBinding.instance.removeObserver(this);
      _cancelar?.cancel();
    });
    if (_ativo) {
      Future.microtask(() async {
        await _apagarApkAntigo();
        await verificar();
      });
    }
    return const EstadoAtualizacao();
  }

  /// Android e Windows instalados de verdade (o teste não tem build). No
  /// Windows a plataforma sai `windows` ([plataformaDaApi]) e o arquivo é o
  /// instalador Inno Setup ([executarInstaladorWindows]).
  bool get _ativo => !kIsWeb && (Platform.isAndroid || Platform.isWindows) && int.tryParse(AppVersao.build) != null;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (this.state.precisaPermissao) {
      // Voltou da tela do sistema: tenta instalar de novo o arquivo já conferido.
      unawaited(_instalarBaixado());
      return;
    }
    unawaited(verificar());
  }

  Future<void> verificar({bool forcar = false}) async {
    if (!_ativo || _verificando || state.baixando) return;
    final agora = DateTime.now();
    if (!forcar && _ultima != null && agora.difference(_ultima!) < _intervalo) return;
    _verificando = true;
    _ultima = agora;
    try {
      final plataforma = plataformaDaApi(ref.read(deviceProfileProvider).plataforma);
      final dio = Dio(BaseOptions(connectTimeout: _limite, receiveTimeout: _limite, sendTimeout: _limite));
      // 404, 503 ou qualquer erro: não faz nada nem mostra nada.
      final v = await buscarVersaoPublicada(dio, '$urlVersoes/$plataforma', limite: _limite);
      if (v != null) _publicar(v);
    } catch (_) {
      // Sem internet: tenta de novo na próxima abertura/volta.
    } finally {
      _verificando = false;
    }
  }

  void _publicar(VersaoPublicada v) {
    final tipo = decidirAtualizacao(
      publicada: v,
      buildInstalado: int.tryParse(AppVersao.build) ?? 0,
      versaoInstalada: AppVersao.versao,
      buildDispensado: ref.read(sharedPrefsProvider).getInt(_chaveDispensado),
    );
    state = EstadoAtualizacao(tipo: tipo, publicada: v);
  }

  /// "Agora não": esconde até sair uma versão mais nova que esta.
  Future<void> agoraNao() async {
    final b = state.publicada?.codigoBuild;
    if (b != null) await ref.read(sharedPrefsProvider).setInt(_chaveDispensado, b);
    _cancelar?.cancel();
    if (state.tipo == TipoAtualizacao.disponivel) {
      state = EstadoAtualizacao(publicada: state.publicada);
    }
  }

  /// "Atualizar": baixa e instala (`arquivo`) ou abre a forma principal.
  Future<void> atualizar() async {
    final v = state.publicada;
    if (v == null || state.baixando) return;
    if (!v.porArquivo || v.link == null) {
      final url = v.formas.isNotEmpty ? v.formas.first.url : v.link;
      if (url != null) await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      return;
    }
    state = state.copyWith(baixando: true, progresso: 0, limparErro: true, precisaPermissao: false);
    final destino = await _caminhoApk();
    final f = File(destino);
    try {
      if (await f.exists()) await f.delete();
      _cancelar = CancelToken();
      // Sempre pelo `link` (segue o redirecionamento; o endereço final não é guardado).
      await Dio(BaseOptions(connectTimeout: const Duration(seconds: 20))).download(
        v.link!,
        destino,
        cancelToken: _cancelar,
        options: Options(followRedirects: true, maxRedirects: 5, receiveTimeout: const Duration(minutes: 2)),
        onReceiveProgress: (recebido, total) {
          final t = total > 0 ? total : (v.tamanho ?? 0);
          if (t > 0) state = state.copyWith(progresso: (recebido / t).clamp(0, 1));
        },
      );
      if (!await arquivoConfere(f, tamanho: v.tamanho, sha256: v.sha256)) {
        if (await f.exists()) await f.delete();
        state = state.copyWith(baixando: false, erro: msgFalhaDownload);
        return;
      }
      state = state.copyWith(baixando: false, progresso: 1);
      await _instalarBaixado();
    } catch (_) {
      try {
        if (await f.exists()) await f.delete();
      } catch (_) {}
      state = state.copyWith(baixando: false, erro: msgFalhaDownload);
    }
  }

  Future<void> _instalarBaixado() async {
    final v = state.publicada;
    final f = File(await _caminhoApk());
    if (v != null && Platform.isWindows) {
      // Confere tamanho, sha256 e a assinatura do painel; só então executa o
      // instalador e fecha o app.
      if (!await executarInstaladorWindows(
        f,
        tamanho: v.tamanho,
        sha256: v.sha256,
        assinatura: v.assinatura,
        chaveId: v.chaveId,
      )) {
        state = state.copyWith(erro: msgFalhaDownload);
      }
      return;
    }
    if (v == null || !await arquivoConfere(f, tamanho: v.tamanho, sha256: v.sha256)) {
      state = state.copyWith(precisaPermissao: false);
      return;
    }
    final r = await Instalador.instalar(f.path);
    if (r == 'permissao') {
      state = state.copyWith(precisaPermissao: true);
      await Instalador.abrirPermissao();
    } else if (r == 'erro') {
      state = state.copyWith(precisaPermissao: false, erro: msgFalhaDownload);
    } else {
      state = state.copyWith(precisaPermissao: false);
    }
  }

  Future<String> _caminhoApk() async {
    final pasta = Directory(p.join((await getTemporaryDirectory()).path, 'atualizacao'));
    if (!await pasta.exists()) await pasta.create(recursive: true);
    return p.join(pasta.path, _arquivo);
  }

  /// O APK de uma atualização anterior é apagado na abertura seguinte.
  Future<void> _apagarApkAntigo() async {
    try {
      final f = File(await _caminhoApk());
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}

final atualizacaoProvider = NotifierProvider<AtualizacaoController, EstadoAtualizacao>(AtualizacaoController.new);
