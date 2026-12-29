import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/device/device_profile.dart';
import '../local/armazenamento_seguro.dart';
import '../local/id_aparelho.dart';
import '../local/preferences.dart';
import 'auth_repository.dart';
import 'modelos_acesso.dart';
import 'regra_aparelho.dart';
import 'regras_acesso.dart';

/// Evento publicado em [eventosTempoRealProvider] quando a conta deixou de
/// existir (recusada ou excluída no painel). Listas e presença limpam o que é dela.
const eventoContaRemovida = 'conta_removida';

/// Este aparelho foi desconectado da conta: a cópia da lista da conta sai dele.
const eventoAparelhoRemovido = 'aparelho_removido';

/// Eventos de tempo real (nome da tabela que mudou). Outros módulos escutam
/// para recarregar a lista do admin, os avisos etc.
final eventosTempoRealProvider = Provider<StreamController<String>>((ref) {
  final c = StreamController<String>.broadcast();
  ref.onDispose(c.close);
  return c;
});

/// Controla o acesso ao app: sessão, perfil, mensalidade, aparelho,
/// manutenção, versão mínima, tempo real e regra offline.
class AcessoController extends Notifier<EstadoAcesso>
    with WidgetsBindingObserver {
  static const _chaveCache = 'acesso.cache';

  /// uid para o qual este aparelho já foi visto registrado (`aparelho_registrado`).
  static const _chaveRegistradoPara = 'aparelho.registrado_para';

  /// Login feito e o aparelho ainda não foi registrado.
  static const _chaveLoginPendente = 'aparelho.login_pendente';
  static const _timeout = Duration(seconds: 15);

  Future<void>? _rodando;
  RealtimeChannel? _canal;
  String? _canalUid;
  RealtimeChannel? _canalConfig;
  bool _removendoConta = false;
  Timer? _debounce;
  Timer? _periodico;
  Timer? _fimDoTeste;
  StreamSubscription<AuthState>? _authSub;

  /// Hora do servidor na última resposta e o tempo corrido desde então, sem
  /// depender do relógio do aparelho (APP-20).
  DateTime? _horaServidor;
  final _desdeHoraServidor = Stopwatch();

  /// A presença registra aqui como parar antes de a sessão ser encerrada.
  Future<void> Function()? pararPresenca;

  /// `aparelhos.id` deste aparelho (para reconhecer o DELETE no tempo real).
  String? _meuAparelhoId;
  String? _deviceIdAtual;
  final _registro = RegistroAparelho();

  SupabaseClient? get _sb => ref.read(supabaseProvider);

  @override
  EstadoAcesso build() {
    WidgetsBinding.instance.addObserver(this);
    _periodico = Timer.periodic(
      const Duration(minutes: 15),
      (_) => verificar(),
    );
    final sb = ref.read(supabaseProvider);
    _authSub = sb?.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedOut) {
        _pararTempoReal();
        state = EstadoAcesso(
          decisao: DecisaoAcesso.semSessao,
          config: state.config,
        );
      }
    });
    ref.onDispose(() {
      WidgetsBinding.instance.removeObserver(this);
      _periodico?.cancel();
      _debounce?.cancel();
      _fimDoTeste?.cancel();
      _authSub?.cancel();
      _pararTempoReal();
      _pararConfigSemSessao();
    });
    Future.microtask(verificar);
    return EstadoAcesso.carregando;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) verificar();
  }

  /// Confere o acesso no servidor (ou no cache, se estiver sem internet).
  Future<void> verificar() => _iniciarVerificacao(gravarUso: true);

  /// Verificação pedida por um evento do servidor: não grava o último acesso,
  /// senão a própria gravação geraria outro evento (APP-20).
  Future<void> _verificarPorEvento() => _iniciarVerificacao(gravarUso: false);

  Future<void> _iniciarVerificacao({required bool gravarUso}) {
    return _rodando ??= _verificar(gravarUso: gravarUso).whenComplete(() => _rodando = null);
  }

  Future<void> _verificar({required bool gravarUso}) async {
    final perfil = ref.read(deviceProfileProvider);
    final sb = _sb;

    if (sb == null) {
      state = kDebugMode
          ? const EstadoAcesso(
              decisao: DecisaoAcesso.liberado,
              modoDesenvolvedor: true,
            )
          : const EstadoAcesso(decisao: DecisaoAcesso.naoConfigurado);
      return;
    }

    final sessao = sb.auth.currentSession;
    if (sessao == null) {
      _pararTempoReal();
      final cfg = await _lerConfig(sb) ?? state.config;
      _iniciarConfigSemSessao(sb);
      DecisaoAcesso d = DecisaoAcesso.semSessao;
      if (cfg.manutencao) {
        d = DecisaoAcesso.manutencao;
      } else if (RegrasAcesso.compararVersoes(
            perfil.versaoApp,
            cfg.versaoMinima,
          ) <
          0) {
        d = DecisaoAcesso.atualizacao;
      }
      state = EstadoAcesso(decisao: d, config: cfg);
      return;
    }

    _pararConfigSemSessao();
    try {
      final resolucao = await ref.read(resolucaoDeviceIdProvider.future);
      if (resolucao.migracaoPendente) await _migrarDeviceId(sb, resolucao);
      final deviceId = await ref.read(deviceIdProvider.future);
      if (_deviceIdAtual != deviceId) {
        // Só o começo (para conferir reinstalação e migração no logcat).
        debugPrint('Aparelho: device_id ${deviceId.substring(0, deviceId.length.clamp(0, 8))}…');
      }
      _deviceIdAtual = deviceId;
      final uid = sessao.user.id;
      final prefs = ref.read(sharedPrefsProvider);
      final registradoPara = prefs.getString(_chaveRegistradoPara);
      final loginPendente = prefs.getBool(_chaveLoginPendente) ?? false;
      final podeInserir = RegraAparelho.podeInserir(uid: uid, registradoPara: registradoPara, loginPendente: loginPendente);
      // O registro vem antes (o servidor confere a vaga); o último acesso, depois,
      // já com a hora que o servidor respondeu.
      if (podeInserir) await _registrarAparelho(sb, uid, deviceId, perfil, podeInserir: true);
      final r = await sb
          .rpc('verificar_acesso', params: {'p_device_id': deviceId})
          .timeout(_timeout);
      final info = InfoAcesso.fromMap(Map<String, dynamic>.from(r as Map));
      _horaServidor = info.servidorAgora;
      _desdeHoraServidor
        ..reset()
        ..start();
      if (info.autenticado && !info.perfilEncontrado) {
        // Conta recusada ou excluída no painel: vence qualquer cache offline.
        await contaRemovida();
        return;
      }
      if (info.aparelhoId != null) _meuAparelhoId = info.aparelhoId;
      if (RegraAparelho.foiRemovido(
        uid: uid,
        registradoPara: registradoPara,
        aparelhoRegistrado: info.aparelhoRegistrado,
        loginPendente: loginPendente,
      )) {
        await aparelhoRemovido();
        return;
      }
      if (info.aparelhoRegistrado) {
        await prefs.setString(_chaveRegistradoPara, uid);
        await prefs.remove(_chaveLoginPendente);
      }
      await _salvarCache(
        CacheAcesso(info: info, verificadoEmLocal: DateTime.now().toUtc()),
      );
      state = RegrasAcesso.avaliar(info, versaoApp: perfil.versaoApp);
      _agendarFimDoTeste();
      _iniciarTempoReal(sb, sessao.user.id);
      if (gravarUso && !podeInserir) {
        await _registrarAparelho(sb, uid, deviceId, perfil, podeInserir: false);
      }
    } on AuthException catch (e) {
      if (_ehErroDeRede(e)) {
        _usarCache(perfil.versaoApp);
      } else {
        // Sessão inválida/expirada: volta para o login. Se o servidor disse que
        // o usuário não existe mais (conta excluída), limpa também os dados dele.
        await contaRemovida(limparDados: usuarioInexistente(e));
      }
    } catch (e) {
      debugPrint('Falha ao verificar acesso: ${e.runtimeType}');
      _usarCache(perfil.versaoApp);
    }
  }

  void _usarCache(String versao) {
    final cache = _lerCache();
    var agora = DateTime.now().toUtc();
    if (cache != null && _horaServidor != null && !agora.isBefore(cache.verificadoEmLocal)) {
      // Atrasar o relógio com o app aberto não estica o teste grátis.
      final corrido = cache.verificadoEmLocal.add(horaServidorEstimada().difference(cache.info.servidorAgora));
      if (agora.isBefore(corrido)) agora = corrido;
    }
    state = RegrasAcesso.avaliarOffline(cache, agoraLocal: agora, versaoApp: versao);
    // Mesma hora usada na regra: o cronômetro para com o aparelho suspenso.
    _agendarFimDoTeste(cache?.info.servidorAgora.add(agora.difference(cache.verificadoEmLocal)));
  }

  /// Teste grátis: confere o acesso na hora exata do fim (APP-21).
  void _agendarFimDoTeste([DateTime? agoraServidor]) {
    _fimDoTeste?.cancel();
    final fim = state.info?.testeAte;
    if (fim == null || state.decisao != DecisaoAcesso.liberado) return;
    final falta = fim.difference(agoraServidor ?? horaServidorEstimada());
    _fimDoTeste = Timer(falta.isNegative ? const Duration(seconds: 1) : falta + const Duration(milliseconds: 500), () {
      if (state.decisao != DecisaoAcesso.liberado) return;
      // Bloqueia na hora, sem esperar a rede; o servidor confirma em seguida.
      _usarCache(ref.read(deviceProfileProvider).versaoApp);
      verificar();
    });
  }

  /// O Supabase Auth respondeu que o usuário do token não existe mais.
  @visibleForTesting
  static bool usuarioInexistente(AuthException e) {
    final c = (e.code ?? '').toLowerCase();
    final m = e.message.toLowerCase();
    return c == 'user_not_found' ||
        m.contains('user not found') ||
        m.contains('user from sub claim') ||
        m.contains('does not exist');
  }

  bool _ehErroDeRede(Object e) {
    if (e is SocketException || e is TimeoutException) return true;
    if (e is AuthRetryableFetchException) return true;
    final s = e.toString().toLowerCase();
    return s.contains('socket') ||
        s.contains('failed host lookup') ||
        s.contains('connection') ||
        s.contains('network');
  }

  /// Item 1 do PROMPT K: troca no servidor o UUID antigo pelo id do ANDROID_ID,
  /// uma vez. Sem a RPC (pedido nº 5) ou com erro, segue com o antigo e tenta na
  /// próxima abertura.
  Future<void> _migrarDeviceId(SupabaseClient sb, ResolucaoId r) async {
    try {
      final res = await sb.rpc('migrar_device_id', params: {'p_antigo': r.id, 'p_novo': r.migrarPara}).timeout(_timeout);
      // {ok: true, resultado: 'migrado' | 'juntado' | 'nada'} (contrato do painel).
      final resultado = res is Map ? res['resultado'] ?? res['motivo'] : null;
      debugPrint('Aparelho: migrar_device_id → $resultado');
      if (res is Map && res['ok'] == false) return; // ex.: device_id_invalido: tenta na próxima abertura
      final prefs = ref.read(sharedPrefsProvider);
      await prefs.setString(chaveDeviceIdMigrado, r.migrarPara!);
      await guardarDeviceId(ref.read(armazenamentoSeguroProvider), prefs, r.migrarPara!);
      ref.invalidate(resolucaoDeviceIdProvider);
      debugPrint('Aparelho: device_id migrado para o id do Android');
    } catch (e) {
      debugPrint('Aparelho: migração do device_id adiada (${e.runtimeType})');
    }
  }

  /// Registra este aparelho (PROMPT K2). Com [podeInserir] (depois de um login,
  /// ou enquanto o aparelho nunca foi visto registrado para este usuário) usa a
  /// RPC `registrar_aparelho`; sem a RPC no banco, update + insert direto. Nas
  /// verificações comuns só atualiza: uma remoção pelo cliente ou pelo admin
  /// nunca é desfeita.
  Future<void> _registrarAparelho(
    SupabaseClient sb,
    String uid,
    String deviceId,
    DeviceProfile perfil, {
    required bool podeInserir,
  }) async {
    final hora = _horaServidorConhecida()?.toIso8601String();
    final prefs = ref.read(sharedPrefsProvider);
    final nome = prefs.getString('aparelho.nome') ?? perfil.nomeSugerido;
    try {
      final r = await _registro.registrar(
        podeInserir: podeInserir,
        rpc: () => sb.rpc('registrar_aparelho', params: {
          'p_device_id': deviceId,
          'p_nome': nome,
          'p_plataforma': perfil.plataforma,
          'p_modelo': perfil.modelo,
          'p_versao_app': perfil.versaoApp,
        }).timeout(_timeout),
        direto: ({required bool inserir}) async {
          final atualizados = await sb
              .from('aparelhos')
              .update({
                'nome': nome,
                'ultimo_acesso': ?hora,
                'versao_app': perfil.versaoApp,
              })
              .eq('usuario_id', uid)
              .eq('device_id', deviceId)
              .select('id')
              .timeout(_timeout);
          if (atualizados.isNotEmpty) return atualizados.first['id']?.toString();
          if (!inserir) return null;
          final inseridos = await sb
              .from('aparelhos')
              .insert({
                'usuario_id': uid,
                'device_id': deviceId,
                'nome': nome,
                'plataforma': perfil.plataforma,
                'modelo': perfil.modelo,
                'versao_app': perfil.versaoApp,
              })
              .select('id')
              .timeout(_timeout);
          return inseridos.isNotEmpty ? inseridos.first['id']?.toString() : null;
        },
      );
      if (r.aparelhoId != null) _meuAparelhoId = r.aparelhoId;
      if (r.motivo != null) debugPrint('Registro do aparelho recusado: ${r.motivo}');
      // Sem vaga: o verificar_acesso a seguir leva à tela de limite de telas.
      if (r.limite) debugPrint('Aparelho: sem tela livre no plano');
    } catch (e) {
      // Depois da verificação o acesso já está decidido: a gravação pode falhar.
      if (podeInserir && _ehErroDeRede(e)) rethrow;
      debugPrint('Registro do aparelho falhou: ${e.runtimeType}');
    }
  }

  void _aoMudar(String tabela) {
    final eventos = ref.read(eventosTempoRealProvider);
    if (!eventos.isClosed) eventos.add(tabela);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), _verificarPorEvento);
  }

  /// UPDATE em `aparelhos`: só reage ao que o app usa (ver [RegraAparelho.updateImporta]).
  @visibleForTesting
  void aoAtualizarAparelho(Map<String, dynamic> linha) {
    if (RegraAparelho.updateImporta(linha, state.info?.aparelhos ?? const [])) _aoMudar('aparelhos');
  }

  void _iniciarTempoReal(SupabaseClient sb, String uid) {
    if (_canal != null && _canalUid == uid) return;
    _pararTempoReal();
    final filtroUsuario = PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'usuario_id',
      value: uid,
    );
    _canalUid = uid;
    _canal = sb.channel('acesso-$uid')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'perfis',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'id',
          value: uid,
        ),
        callback: (p) {
          if (p.eventType == PostgresChangeEvent.delete) {
            // O próprio perfil foi apagado (recusado ou excluído no painel).
            unawaited(contaRemovida());
            return;
          }
          _aoMudar('perfis');
        },
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'mensalidades',
        filter: filtroUsuario,
        callback: (_) => _aoMudar('mensalidades'),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'aparelhos',
        filter: filtroUsuario,
        callback: (p) {
          if (p.eventType == PostgresChangeEvent.update) {
            aoAtualizarAparelho(p.newRecord);
          } else {
            _aoMudar('aparelhos');
          }
        },
      )
      // DELETE não respeita filtro no tempo real e traz só a chave: confere se é
      // a linha deste aparelho (desconectado pelo cliente ou pelo admin).
      ..onPostgresChanges(
        event: PostgresChangeEvent.delete,
        schema: 'public',
        table: 'aparelhos',
        callback: (p) {
          final dev = _deviceIdAtual;
          if (dev != null && RegraAparelho.deleteEhDeste(p.oldRecord, meuAparelhoId: _meuAparelhoId, deviceId: dev)) {
            unawaited(aparelhoRemovido());
          }
        },
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'listas',
        filter: filtroUsuario,
        callback: (_) => _aoMudar('listas'),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'avisos',
        callback: (_) => _aoMudar('avisos'),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'config_app',
        callback: (_) => _aoMudar('config_app'),
      )
      ..subscribe();
  }

  /// Lê `config_app` (permitido sem login pelo RLS `config_ler_publico`).
  Future<AppConfig?> _lerConfig(SupabaseClient sb) async {
    try {
      final linhas = await sb.from('config_app').select('chave, valor').timeout(_timeout);
      return AppConfig.fromMap({for (final l in linhas) l['chave'] as String: l['valor']});
    } catch (_) {
      return null;
    }
  }

  /// Relê `config_app` (ex.: ao abrir a tela de login) sem refazer a verificação.
  Future<void> atualizarConfig() async {
    final sb = _sb;
    if (sb == null) return;
    final cfg = await _lerConfig(sb);
    if (cfg == null) return;
    state = EstadoAcesso(
      decisao: state.decisao,
      info: state.info,
      config: cfg,
      offline: state.offline,
      avisoVencimento: state.avisoVencimento,
      emTolerancia: state.emTolerancia,
      diasParaVencer: state.diasParaVencer,
      modoDesenvolvedor: state.modoDesenvolvedor,
    );
  }

  /// Sem sessão (login/cadastro): escuta só `config_app`, para "Criar conta"
  /// sumir/voltar na hora quando o admin muda "Novos cadastros".
  void _iniciarConfigSemSessao(SupabaseClient sb) {
    if (_canalConfig != null) return;
    try {
      _canalConfig = sb.channel('config-publico')
        ..onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'config_app',
          callback: (_) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 700), verificar);
          },
        )
        ..subscribe();
    } catch (_) {
      _canalConfig = null;
    }
  }

  void _pararConfigSemSessao() {
    final c = _canalConfig;
    _canalConfig = null;
    if (c != null) {
      try {
        _sb?.removeChannel(c);
      } catch (_) {}
    }
  }

  /// A conta deixou de existir (recusada/excluída no painel, ou token de um
  /// usuário apagado): avisa listas e presença, apaga a sessão local e o cache
  /// de acesso e volta ao login, sem tela de erro e sem esperar a rede.
  Future<void> contaRemovida({bool limparDados = true}) async {
    if (_removendoConta) return;
    _removendoConta = true;
    try {
      _pararTempoReal();
      final eventos = ref.read(eventosTempoRealProvider);
      if (limparDados && !eventos.isClosed) eventos.add(eventoContaRemovida);
      await _esquecerRegistro();
      await _limparCache();
      await ref.read(authRepositoryProvider).sair();
      state = EstadoAcesso(decisao: DecisaoAcesso.semSessao, config: state.config);
    } finally {
      _removendoConta = false;
    }
  }

  /// Este aparelho foi desconectado da conta: sai da conta aqui (sessão e cache
  /// de acesso), como num logout normal. A cópia da lista da conta sai; as listas
  /// que existem só no aparelho ficam.
  Future<void> aparelhoRemovido() async {
    debugPrint('Aparelho: desconectado da conta; saindo');
    final eventos = ref.read(eventosTempoRealProvider);
    if (!eventos.isClosed) eventos.add(eventoAparelhoRemovido);
    await contaRemovida(limparDados: false);
  }

  Future<void> _esquecerRegistro() async {
    _meuAparelhoId = null;
    final prefs = ref.read(sharedPrefsProvider);
    await prefs.remove(_chaveRegistradoPara);
    await prefs.remove(_chaveLoginPendente);
  }

  /// Hora estimada do servidor (decisão #13): `servidor_agora` da última
  /// verificação + o tempo decorrido desde então. Nunca só o relógio do aparelho.
  DateTime horaServidorEstimada() => _horaServidorConhecida() ?? DateTime.now().toUtc();

  DateTime? _horaServidorConhecida() {
    final base = _horaServidor;
    if (base != null) return base.add(_desdeHoraServidor.elapsed);
    final c = _lerCache();
    if (c == null) return null;
    final decorrido = DateTime.now().toUtc().difference(c.verificadoEmLocal.toUtc());
    if (decorrido.isNegative) return c.info.servidorAgora;
    return c.info.servidorAgora.add(decorrido);
  }

  void _pararTempoReal() {
    final c = _canal;
    _canal = null;
    _canalUid = null;
    if (c != null) {
      try {
        _sb?.removeChannel(c);
      } catch (_) {}
    }
  }

  CacheAcesso? _lerCache() {
    try {
      final s = ref.read(sharedPrefsProvider).getString(_chaveCache);
      if (s == null) return null;
      return CacheAcesso.fromMap(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> _salvarCache(CacheAcesso c) => ref
      .read(sharedPrefsProvider)
      .setString(_chaveCache, jsonEncode(c.toMap()));

  Future<void> _limparCache() =>
      ref.read(sharedPrefsProvider).remove(_chaveCache);

  /// Desconecta um aparelho da conta. Se for este, sai da conta aqui na hora.
  Future<void> removerAparelho(String aparelhoId, {required bool atual}) async {
    final sb = _sb;
    if (sb == null) return;
    final r = await sb.rpc('remover_aparelho', params: {'p_aparelho_id': aparelhoId}).timeout(_timeout);
    // {ok: false, motivo: 'nao_encontrado'}: já tinha saído da conta; segue igual.
    if (r is Map && r['ok'] == false) debugPrint('Aparelho: remover_aparelho → ${r['motivo']}');
    if (atual) {
      await aparelhoRemovido();
    } else {
      await verificar();
    }
  }

  /// Depois de entrar ou criar conta.
  Future<void> aposLogin() async {
    await _limparCache();
    // Só aqui (e enquanto não aparecer registrado) o app pode inserir o aparelho.
    await ref.read(sharedPrefsProvider).setBool(_chaveLoginPendente, true);
    await verificar();
  }

  /// "Assistindo agora" desligado enquanto ainda há sessão (APP-20). Sem
  /// internet, sai do mesmo jeito: o painel descarta o sinal em 10 min.
  Future<void> _desligarAssistindo() async {
    try {
      await () async {
        await pararPresenca?.call();
        final sb = _sb;
        final uid = sb?.auth.currentUser?.id;
        if (sb == null || uid == null) return;
        final deviceId = await ref.read(deviceIdProvider.future);
        await sb
            .from('aparelhos')
            .update({'assistindo_agora': false, 'ultimo_acesso': ?_horaServidorConhecida()?.toIso8601String()})
            .eq('usuario_id', uid)
            .eq('device_id', deviceId);
      }().timeout(const Duration(seconds: 4));
    } catch (e) {
      debugPrint('Presença: não desligou ao sair (${e.runtimeType})');
    }
  }

  Future<void> sair() async {
    _pararTempoReal();
    await _desligarAssistindo();
    await _esquecerRegistro();
    await ref.read(authRepositoryProvider).sair();
    await _limparCache();
    state = EstadoAcesso(decisao: DecisaoAcesso.semSessao, config: state.config);
  }
}

final acessoProvider = NotifierProvider<AcessoController, EstadoAcesso>(
  AcessoController.new,
);

/// Número de WhatsApp de suporte (`config_app.whatsapp_suporte` tem prioridade).
final whatsappSuporteProvider = Provider<String>(
  (ref) => ref.watch(acessoProvider.select((a) => a.config.whatsappSuporte)),
);

/// O usuário já escolheu o nome deste aparelho?
final nomeAparelhoDefinidoProvider = StateProvider<bool>(
  (ref) =>
      ref.read(sharedPrefsProvider).getBool('aparelho.nome_definido') ?? false,
);
