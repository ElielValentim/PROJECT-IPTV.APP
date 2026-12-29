import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../local/armazenamento_seguro.dart';
import 'acesso_controller.dart';
import 'auth_repository.dart';
import 'modelos_acesso.dart';

/// "Assistindo agora" (`aparelhos.assistindo_agora`).
///
/// O cartão "Agora no app" do painel conta o aparelho com `assistindo_agora =
/// true` e `ultimo_acesso` nos últimos 10 min. Regras (PROMPT_LIGACAO_PAINEL §1):
/// - primeiro quadro no player em tela cheia → `true` (a prévia ao vivo não conta);
/// - enquanto toca → renova `ultimo_acesso` a cada 5 min;
/// - pausado com o player aberto continua contando; passou de 10 min → `false`;
/// - saiu do player, fim, erro, segundo plano, logout → `false`;
/// - trocas rápidas (canal a canal) esperam 2 s antes de gravar;
/// - sem internet: guarda o estado e tenta de novo a cada minuto. Nunca avisa
///   o usuário nem trava o player.
class LogicaPresenca {
  LogicaPresenca({required this.gravar});

  /// Grava no servidor. Lança erro se não conseguiu (tenta de novo depois).
  final Future<void> Function(bool assistindo) gravar;

  static const renovar = Duration(minutes: 5);
  static const limitePausa = Duration(minutes: 10);
  static const espera = Duration(seconds: 2);
  static const novaTentativa = Duration(minutes: 1);

  bool _playerAberto = false;
  bool _pausado = false;
  bool _pausaLonga = false;
  bool _primeiroPlano = true;
  bool _logado = true;

  /// Último valor confirmado no servidor (`null` = nunca gravado nesta sessão).
  bool? _gravado;
  bool _gravando = false;
  Future<void>? _emCurso;

  Timer? _espera;
  Timer? _renovacao;
  Timer? _pausaTimer;
  Timer? _tentativa;

  @visibleForTesting
  bool? get gravado => _gravado;

  /// O que deveria estar no servidor agora.
  bool get assistindo => _playerAberto && _primeiroPlano && _logado && !(_pausado && _pausaLonga);

  /// Primeiro quadro / voltou a tocar.
  void tocando() {
    _playerAberto = true;
    _pausado = false;
    _pausaLonga = false;
    _pausaTimer?.cancel();
    _agendar();
  }

  /// Pausado pelo usuário com o player aberto.
  void pausado() {
    if (!_playerAberto || _pausado) return;
    _pausado = true;
    _pausaTimer?.cancel();
    _pausaTimer = Timer(limitePausa, () {
      _pausaLonga = true;
      _agendar(imediato: true);
    });
  }

  /// Saiu do player (Voltar, fim do conteúdo, erro que fecha o player).
  void parou() {
    if (!_playerAberto) return;
    _playerAberto = false;
    _pausado = false;
    _pausaTimer?.cancel();
    _agendar();
  }

  /// App foi para segundo plano (`paused`/`detached`) ou voltou.
  void primeiroPlano(bool frente) {
    if (_primeiroPlano == frente) return;
    _primeiroPlano = frente;
    // Ao sair, grava na hora: o sistema pode encerrar o app.
    _agendar(imediato: !frente);
  }

  /// Logout ou conta removida: grava `false` sem esperar.
  void deslogado() {
    _logado = false;
    _playerAberto = false;
    _pausaTimer?.cancel();
    _agendar(imediato: true);
  }

  /// Vai sair da conta: nada mais é gravado, e quem chama grava o `false` depois
  /// da gravação que estiver em curso (senão um `true` atrasado ficaria por último).
  Future<void> encerrar() async {
    _logado = false;
    _playerAberto = false;
    for (final t in [_espera, _renovacao, _pausaTimer, _tentativa]) {
      t?.cancel();
    }
    _renovacao = null;
    _tentativa = null;
    _gravado = null;
    try {
      await _emCurso;
    } catch (_) {}
    _espera?.cancel();
    _tentativa?.cancel();
    _tentativa = null;
    _gravado = null;
  }

  void logado() {
    _logado = true;
  }

  void _agendar({bool imediato = false}) {
    _espera?.cancel();
    if (imediato) {
      unawaited(_sincronizar());
    } else {
      _espera = Timer(espera, () => unawaited(_sincronizar()));
    }
  }

  Future<void> _sincronizar({bool renovando = false}) async {
    final alvo = assistindo;
    _ajustarRenovacao(alvo);
    if (!renovando && _gravado == alvo) return;
    if (_gravado == null && !alvo) return; // nada a desfazer
    if (_gravando) {
      // Outra gravação em andamento: confere de novo logo depois.
      _espera?.cancel();
      _espera = Timer(espera, () => unawaited(_sincronizar()));
      return;
    }
    _gravando = true;
    try {
      await (_emCurso = gravar(alvo));
      _gravado = alvo;
      _tentativa?.cancel();
      _tentativa = null;
    } catch (_) {
      // Sem internet: guarda e tenta de novo.
      _tentativa?.cancel();
      _tentativa = Timer(novaTentativa, () => unawaited(_sincronizar(renovando: renovando)));
    } finally {
      _gravando = false;
      _emCurso = null;
    }
    // O estado pode ter mudado enquanto gravava.
    if (assistindo != _gravado && _tentativa == null) _agendar();
  }

  void _ajustarRenovacao(bool assistindo) {
    if (assistindo) {
      _renovacao ??= Timer.periodic(renovar, (_) => unawaited(_sincronizar(renovando: true)));
    } else {
      _renovacao?.cancel();
      _renovacao = null;
    }
  }

  void dispose() {
    for (final t in [_espera, _renovacao, _pausaTimer, _tentativa]) {
      t?.cancel();
    }
  }
}

/// Liga a [LogicaPresenca] ao Supabase, ao ciclo de vida do app e ao acesso.
class PresencaController extends Notifier<void> with WidgetsBindingObserver {
  late final LogicaPresenca _logica = LogicaPresenca(gravar: _gravar);
  StreamSubscription<String>? _eventos;

  @override
  void build() {
    WidgetsBinding.instance.addObserver(this);
    _eventos = ref.read(eventosTempoRealProvider).stream.listen((e) {
      if (e == eventoContaRemovida) _logica.deslogado();
    });
    ref.listen(acessoProvider.select((a) => a.decisao), (antes, depois) {
      if (depois == DecisaoAcesso.semSessao) {
        _logica.deslogado();
      } else if (depois == DecisaoAcesso.liberado) {
        _logica.logado();
      }
    });
    final acesso = ref.read(acessoProvider.notifier);
    acesso.pararPresenca = _logica.encerrar;
    ref.onDispose(() {
      acesso.pararPresenca = null;
      WidgetsBinding.instance.removeObserver(this);
      _eventos?.cancel();
      _logica.dispose();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused || AppLifecycleState.detached:
        _logica.primeiroPlano(false);
      case AppLifecycleState.resumed:
        _logica.primeiroPlano(true);
      default:
        break;
    }
  }

  void tocando() => _logica.tocando();
  void pausado() => _logica.pausado();
  void parou() => _logica.parou();

  Future<void> _gravar(bool assistindo) async {
    final sb = ref.read(supabaseProvider);
    final uid = sb?.auth.currentUser?.id;
    if (sb == null || uid == null) return; // sem conta: nada a gravar
    final deviceId = await ref.read(deviceIdProvider.future);
    // Hora estimada do servidor (decisão #13), nunca só o relógio do aparelho.
    final agora = ref.read(acessoProvider.notifier).horaServidorEstimada();
    await sb
        .from('aparelhos')
        .update({'assistindo_agora': assistindo, 'ultimo_acesso': agora.toUtc().toIso8601String()})
        .eq('usuario_id', uid)
        .eq('device_id', deviceId)
        .timeout(const Duration(seconds: 10));
    if (kDebugMode) debugPrint('Presença: assistindo_agora = $assistindo');
  }
}

final presencaProvider = NotifierProvider<PresencaController, void>(PresencaController.new);
