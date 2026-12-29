import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../core/aviso_global.dart';
import '../../core/constants.dart';
import '../../core/device/device_profile.dart';
import '../../core/errors.dart';
import '../../core/versao.dart';
import '../../data/iptv/sincronizador.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/listas_store.dart';
import '../../data/local/preferences.dart';
import '../../data/supabase/acesso_controller.dart';
import '../../data/supabase/auth_repository.dart';
import '../../data/supabase/lista_conta_api.dart';
import '../../data/supabase/modelos_acesso.dart';
import '../conteudo/providers.dart';
import 'prefs_da_lista.dart';

/// User-agent usado nas requisições e no player.
final userAgentProvider = Provider<String>((ref) {
  final custom = ref.watch(settingsProvider.select((s) => s.userAgent)).trim();
  if (custom.isNotEmpty) return custom;
  return 'VNEXUS TV/${ref.watch(deviceProfileProvider).versaoApp}';
});

final sincronizadorProvider = Provider<Sincronizador>((ref) {
  final s = ref.watch(settingsProvider);
  return Sincronizador(
    repo: ref.watch(catalogoRepositoryProvider),
    userAgent: s.userAgent.trim(),
    versaoApp: ref.watch(deviceProfileProvider).versaoApp,
    aoDetectarConexao: (lista, {ua, base}) => ref
        .read(listasProvider.notifier)
        .salvarConexao(lista.id, ua: ua ?? lista.uaDetectado, base: base ?? lista.baseDetectada),
    ajusteFusoHoras: s.fusoEpgHoras,
    formatoXtream: s.formatoXtream,
  );
});

class EstadoListas {
  const EstadoListas({
    this.listas = const [],
    this.ativaId,
    this.carregado = false,
    this.contaLida = false,
    this.erroConta,
  });
  final List<ListaConfig> listas;
  final String? ativaId;
  final bool carregado;

  /// O servidor já respondeu (ou falhou) sobre a lista da conta. Antes disso o
  /// app não pede para cadastrar uma lista.
  final bool contaLida;

  /// Por que a última leitura da conta falhou (`null` = deu certo).
  final String? erroConta;

  ListaConfig? get ativa {
    for (final l in listas) {
      if (l.id == ativaId) return l;
    }
    return null;
  }

  /// A lista guardada na conta (no máximo uma).
  ListaConfig? get daConta => listas.where((l) => l.naConta).firstOrNull;

  EstadoListas com({List<ListaConfig>? listas, String? ativaId, bool? contaLida}) => EstadoListas(
    listas: listas ?? this.listas,
    ativaId: ativaId ?? this.ativaId,
    carregado: true,
    contaLida: contaLida ?? this.contaLida,
    erroConta: erroConta,
  );
}

/// Id do usuário da sessão atual (`null` sem login ou sem servidor).
final uidContaProvider = Provider<String? Function()>(
  (ref) => () => ref.read(supabaseProvider)?.auth.currentUser?.id,
);

final prefsDaListaProvider = Provider<PrefsDaLista>(
  (ref) => PrefsDaLista(ref.watch(sharedPrefsProvider), ref.watch(catalogoRepositoryProvider)),
);

/// Lista da conta (do admin ou do cliente, igual em todos os aparelhos) + listas
/// que existem só neste aparelho.
class ListasController extends Notifier<EstadoListas> {
  static const _chaveAtiva = 'lista.ativa';

  /// De qual usuário é a cópia local da lista da conta.
  static const _chaveDono = 'lista.conta_dono';

  /// Releitura quando o tempo real pode ter perdido o aviso.
  static const _releitura = Duration(minutes: 10);

  StreamSubscription<String>? _sub;
  Timer? _debounce;
  Future<void>? _lendo;
  bool _lerDeNovo = false;
  DateTime? _ultimaLeitura;

  /// Usuário para quem a última leitura deu certo.
  String? _lidaPara;
  late Future<void> _copiaLida;

  ListasStore get _store => ref.read(listasStoreProvider);
  ListaContaApi get _api => ref.read(listaContaApiProvider);
  CatalogoRepository get _repo => ref.read(catalogoRepositoryProvider);
  PrefsDaLista get _prefsLista => ref.read(prefsDaListaProvider);
  String? get _uid => ref.read(uidContaProvider)();

  @override
  EstadoListas build() {
    _sub = ref.read(eventosTempoRealProvider).stream.listen((evento) {
      if (evento == 'listas') {
        // Só avisa que mudou: o conteúdo vem sempre pela rota do painel.
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 500), recarregarConta);
      }
      if (evento == eventoContaRemovida) limparDaConta();
      if (evento == eventoAparelhoRemovido) _esquecerDaConta();
    });
    ref.onDispose(() {
      _sub?.cancel();
      _debounce?.cancel();
    });
    ref.listen(acessoProvider, (antes, depois) {
      final usuario = depois.info?.usuario;
      if (usuario == null) return;
      // Entrou na conta: a lista dela ainda não foi lida.
      if (usuario != antes?.info?.usuario) {
        final u = _ultimaLeitura;
        final agoraMesmo = _lidaPara == _uid && u != null && DateTime.now().difference(u).inSeconds < 30;
        if (!agoraMesmo) _lerDoZero();
        return;
      }
      if (depois.decisao != DecisaoAcesso.liberado || depois.offline) return;
      final u = _ultimaLeitura;
      if (antes?.decisao != DecisaoAcesso.liberado && _lidaPara != _uid) {
        _lerDoZero(); // aprovado, pagou ou ganhou vaga: antes o servidor negava
      } else if (state.erroConta != null || u == null || DateTime.now().difference(u) > _releitura) {
        recarregarConta();
      }
    });
    _copiaLida = Future.microtask(_lerCopia);
    _copiaLida.then((_) => recarregarConta());
    return const EstadoListas();
  }

  /// Listas guardadas no aparelho, para abrir sem esperar a rede.
  Future<void> _lerCopia() async {
    final proprias = await _store.listasDoUsuario();
    final daConta = await _store.listasDaConta();
    if (_ehDeOutraConta) {
      // A cópia é de outra conta: nunca aparece para quem entrou agora.
      _publicar(proprias);
      await _descartarCopia(daConta);
      return;
    }
    _publicar([...daConta, ...proprias]);
  }

  bool get _ehDeOutraConta {
    final uid = _uid;
    final dono = ref.read(sharedPrefsProvider).getString(_chaveDono);
    return uid != null && dono != null && uid != dono;
  }

  Future<void> _descartarCopia(List<ListaConfig> daConta) async {
    await _store.salvarListasDaConta(const []);
    await ref.read(sharedPrefsProvider).remove(_chaveDono);
    for (final l in daConta) {
      await _guardarPessoaisDe(l.id);
    }
  }

  /// Lê a conta fazendo a abertura esperar, em vez de pedir uma lista antes.
  void _lerDoZero() {
    if (!state.carregado) return; // a carga inicial já vai ler
    if (_ehDeOutraConta) {
      final antigas = state.listas.where((l) => l.naConta).toList();
      _publicar(_doAparelho, contaLida: false);
      _copiaLida = _descartarCopia(antigas);
    } else {
      state = state.com(contaLida: false);
    }
    recarregarConta();
  }

  void _publicar(List<ListaConfig> listas, {bool? contaLida, String? erroConta}) {
    final prefs = ref.read(sharedPrefsProvider);
    var ativa = prefs.getString(_chaveAtiva);
    if (ativa == null || !listas.any((l) => l.id == ativa)) {
      // Prioridade: lista da conta; senão a primeira do aparelho.
      ativa = listas.isEmpty ? null : listas.first.id;
      if (ativa == null) {
        prefs.remove(_chaveAtiva);
      } else {
        prefs.setString(_chaveAtiva, ativa);
      }
    }
    state = EstadoListas(
      listas: listas,
      ativaId: ativa,
      carregado: true,
      contaLida: contaLida ?? state.contaLida,
      erroConta: erroConta,
    );
  }

  /// Lê a lista da conta no servidor. Chamadas ao mesmo tempo viram uma só, e
  /// um aviso que chega no meio provoca mais uma leitura no fim.
  Future<void> recarregarConta() {
    if (_lendo != null) {
      _lerDeNovo = true;
      return _lendo!;
    }
    return _lendo = () async {
      try {
        do {
          _lerDeNovo = false;
          await _lerConta();
        } while (_lerDeNovo);
      } finally {
        _lendo = null;
      }
    }();
  }

  Future<void> _lerConta() async {
    await _copiaLida;
    final uid = _uid;
    if (uid == null) {
      // Sem servidor configurado (modo de desenvolvimento) não há o que esperar.
      if (ref.read(supabaseProvider) == null && state.carregado) state = state.com(contaLida: true);
      return;
    }
    final prefs = ref.read(sharedPrefsProvider);
    _ultimaLeitura = DateTime.now();
    try {
      final nova = await _api.ler();
      if (_uid != uid) return; // saiu ou trocou de conta no meio
      _lidaPara = uid;
      await prefs.setString(_chaveDono, uid);
      await _aplicarDaConta(nova);
    } catch (e) {
      // Sem internet, servidor fora ou acesso negado: a cópia local continua.
      // Quem bloqueia o uso é a verificação de acesso.
      if (_uid != uid) return;
      _lidaPara = null;
      _publicar(state.listas, contaLida: true, erroConta: mensagemAmigavel(e));
    }
  }

  List<ListaConfig> get _doAparelho => state.listas.where((l) => !l.naConta).toList();

  /// Põe [nova] como a lista da conta neste aparelho (`null` = a conta ficou sem
  /// lista) e baixa o catálogo quando o conteúdo mudou.
  Future<void> _aplicarDaConta(ListaConfig? nova) async {
    final antigas = state.listas.where((l) => l.naConta).toList();
    final idNovo = nova?.id;
    final antiga = antigas.where((l) => l.id == idNovo).firstOrNull;
    if (nova != null && antiga != null && antiga.mesmaFonte(nova)) {
      // Mantém o que a conexão já descobriu (UA e endereço final).
      nova = nova.comConexao(ua: antiga.uaDetectado, base: antiga.baseDetectada).comUserAgentManual(antiga.userAgentManual);
    }
    if (antiga != null && nova != null && antiga.outroConteudo(nova)) await _prefsLista.marcarFonteMudou(nova.id);
    await _store.salvarListasDaConta([?nova]);
    for (final l in antigas) {
      if (l.id != idNovo) await _guardarPessoaisDe(l.id);
    }
    _publicar([?nova, ..._doAparelho], contaLida: true);

    if (nova == null || antiga == null || state.ativaId != nova.id) return;
    if (!antiga.mesmaFonte(nova)) {
      unawaited(ref.read(syncProvider.notifier).sincronizar(nova, forcar: true));
    } else if (listaAtualizadaPeloPainel(antiga, nova)) {
      // "Atualizar" no painel (`atualizado_em`): baixa de novo em segundo
      // plano, sem tirar a pessoa da tela nem parar o player.
      unawaited(_atualizarEmSegundoPlano(nova));
    }
  }

  /// A lista saiu da conta: o catálogo é apagado, mas favoritos, "Continuar
  /// assistindo" e bloqueios esperam, pelo nome, a próxima lista.
  Future<void> _guardarPessoaisDe(String id) async {
    await _prefsLista.guardarAntesDaTroca(id, saiu: true);
    await _repo.arquivarPessoais(id);
    await _repo.apagarCatalogo(id);
  }

  /// Este aparelho foi desconectado da conta: a cópia da lista dela sai daqui.
  /// Volta sozinha quando a pessoa entrar de novo.
  Future<void> _esquecerDaConta() async {
    final daConta = state.listas.where((l) => l.naConta).toList();
    _lidaPara = null;
    _publicar(_doAparelho, contaLida: false);
    await _descartarCopia(daConta);
  }

  Future<void> _atualizarEmSegundoPlano(ListaConfig lista) async {
    final sync = ref.read(syncProvider.notifier);
    await sync.sincronizar(lista, forcar: true);
    final s = ref.read(syncProvider);
    if (!s.rodando && s.erro == null && s.listaId == lista.id) ref.avisar('Lista atualizada');
  }

  /// A conta foi recusada/excluída: apaga as listas e o catálogo dela deste aparelho.
  Future<void> limparDaConta() async {
    final todas = state.listas;
    final repo = ref.read(catalogoRepositoryProvider);
    for (final l in todas) {
      try {
        await repo.apagarLista(l.id);
      } catch (_) {}
      if (l.caminhoArquivo != null) {
        try {
          await File(l.caminhoArquivo!).delete();
        } catch (_) {}
      }
    }
    await _store.salvarListasDaConta(const []);
    await _store.salvarListasDoUsuario(const []);
    await ref.read(sharedPrefsProvider).remove(_chaveAtiva);
    await ref.read(sharedPrefsProvider).remove(_chaveDono);
    state = const EstadoListas(carregado: true);
  }

  Future<void> definirAtiva(String id) async {
    await ref.read(sharedPrefsProvider).setString(_chaveAtiva, id);
    state = state.com(ativaId: id);
  }

  /// Cadastra uma lista. Com login, Xtream e M3U vão para a conta (aparecem em
  /// todos os aparelhos); arquivo fica só neste aparelho.
  Future<ListaConfig> adicionar(ListaConfig nova, {bool ativar = true}) async {
    if (_uid != null) {
      _exigirSemListaNaConta();
      if (nova.tipo != TipoLista.arquivo) {
        final gravada = await _gravarNova(nova);
        await _aplicarDaConta(gravada);
        if (ativar || state.ativaId == null) await definirAtiva(gravada.id);
        return gravada;
      }
    }
    final proprias = [..._doAparelho, nova];
    await _store.salvarListasDoUsuario(proprias);
    state = state.com(listas: [...state.listas.where((l) => l.naConta), ...proprias]);
    if (ativar || state.ativaId == null) await definirAtiva(nova.id);
    return nova;
  }

  void _exigirSemListaNaConta() {
    final l = state.daConta;
    if (l == null) return;
    throw AppException(
      l.doAdmin
          ? 'Sua conta já tem uma lista enviada pelo administrador. Para usar outra, peça a remoção dela em Minhas listas.'
          : 'Sua conta já tem uma lista. Para usar outra, edite ou remova a atual em Minhas listas.',
    );
  }

  /// Confere no servidor que a conta continua sem lista antes de gravar: sem
  /// isso, a lista cadastrada agora há pouco em outro aparelho seria trocada.
  Future<ListaConfig> _gravarNova(ListaConfig nova) async {
    final atual = await _api.ler();
    if (atual != null) {
      await _aplicarDaConta(atual);
      _exigirSemListaNaConta();
    }
    return _gravar(nova);
  }

  Future<ListaConfig> _gravar(ListaConfig l, {String? versao}) async {
    try {
      return await _api.gravar(l, versao: versao);
    } on ErroPainel catch (e) {
      // Outro aparelho ou o admin mudou a lista: mostra a que está valendo.
      if (e.codigo == 'conflito' || e.codigo == 'lista_do_admin') await recarregarConta();
      rethrow;
    }
  }

  /// "Guardar na minha conta": sobe uma lista que só existe neste aparelho, com
  /// a confirmação já dada na tela. Favoritos e histórico vão junto.
  Future<void> guardarNaConta(String id) async {
    final l = _doAparelho.where((l) => l.id == id).firstOrNull;
    if (l == null) return;
    _exigirSemListaNaConta();
    final gravada = await _gravarNova(l);
    await _repo.moverLista(l.id, gravada.id);
    await _prefsLista.mover(l.id, gravada.id);
    final proprias = _doAparelho.where((x) => x.id != id).toList();
    await _store.salvarListasDaConta([gravada]);
    await _store.salvarListasDoUsuario(proprias);
    if (state.ativaId == id) await ref.read(sharedPrefsProvider).setString(_chaveAtiva, gravada.id);
    _publicar([gravada, ...proprias], contaLida: true);
  }

  Future<void> editar(ListaConfig editada) async {
    if (editada.doAdmin) throw const AppException('A lista enviada pelo administrador não pode ser editada.');
    final antes = state.listas.where((l) => l.id == editada.id).firstOrNull;
    if (antes != null && antes.naConta) {
      if (antes.doAdmin) throw const AppException('A lista enviada pelo administrador não pode ser editada.');
      // `_aplicarDaConta` baixa o catálogo de novo se o conteúdo mudou.
      await _aplicarDaConta(await _gravar(editada, versao: antes.versaoConta));
      return;
    }
    if (antes != null && antes.outroConteudo(editada)) await _prefsLista.marcarFonteMudou(editada.id);
    final proprias = [for (final l in _doAparelho) l.id == editada.id ? editada : l];
    await _store.salvarListasDoUsuario(proprias);
    state = state.com(listas: [...state.listas.where((l) => l.naConta), ...proprias]);
    if (antes != null && !antes.mesmaFonte(editada)) {
      unawaited(ref.read(syncProvider.notifier).sincronizar(editada, forcar: true));
    }
  }

  /// Guarda o User-Agent e o endereço que funcionaram (sem republicar a tela
  /// se nada mudou).
  Future<void> salvarConexao(String id, {String? ua, String? base}) async {
    final alvo = state.listas.where((l) => l.id == id).firstOrNull;
    if (alvo == null || (alvo.uaDetectado == ua && alvo.baseDetectada == base)) return;
    final nova = alvo.comConexao(ua: ua, base: base);
    final todas = [for (final l in state.listas) l.id == id ? nova : l];
    if (nova.naConta) {
      await _store.salvarListasDaConta(todas.where((l) => l.naConta).toList());
    } else {
      await _store.salvarListasDoUsuario(todas.where((l) => !l.naConta).toList());
    }
    state = state.com(listas: todas);
  }

  /// Escolhe o User-Agent da lista à mão (`null` = automático). Vale também
  /// para listas do administrador (é uma preferência deste aparelho).
  Future<void> definirUserAgent(String id, String? ua) async {
    final alvo = state.listas.where((l) => l.id == id).firstOrNull;
    if (alvo == null) return;
    final nova = alvo.comUserAgentManual(ua);
    final todas = [for (final l in state.listas) l.id == id ? nova : l];
    if (nova.naConta) {
      await _store.salvarListasDaConta(todas.where((l) => l.naConta).toList());
    } else {
      await _store.salvarListasDoUsuario(todas.where((l) => !l.naConta).toList());
    }
    state = state.com(listas: todas);
  }

  Future<void> remover(String id) async {
    final alvo = state.listas.where((l) => l.id == id).firstOrNull;
    if (alvo == null) return;
    if (alvo.doAdmin) throw const AppException('A lista enviada pelo administrador não pode ser removida.');
    if (alvo.naConta) {
      try {
        await _api.remover();
      } on ErroPainel catch (e) {
        if (e.codigo == 'lista_do_admin') await recarregarConta();
        rethrow;
      }
      await _aplicarDaConta(null);
      return;
    }
    final proprias = _doAparelho.where((l) => l.id != id).toList();
    await _store.salvarListasDoUsuario(proprias);
    await _repo.apagarLista(id);
    if (alvo.caminhoArquivo != null) {
      try {
        await File(alvo.caminhoArquivo!).delete();
      } catch (_) {}
    }
    _publicar([...state.listas.where((l) => l.naConta), ...proprias]);
  }

  /// Pede ao admin para remover a lista que ele enviou. `true` = pedido novo.
  Future<bool> pedirRemocao() async {
    try {
      return await _api.pedirRemocao(
        plataforma: ref.read(deviceProfileProvider).plataforma,
        versaoApp: AppVersao.versao,
      );
    } on ErroPainel catch (e) {
      if (e.codigo == 'sem_lista' || e.codigo == 'nao_e_do_admin') await recarregarConta();
      rethrow;
    }
  }

  /// Guarda uma cópia local de um arquivo ou texto M3U.
  static Future<String> guardarArquivo({String? origem, String? texto}) async {
    final pasta = await Sincronizador.pastaListas();
    final destino = p.join(pasta, '${const Uuid().v4()}.m3u');
    if (origem != null) {
      await File(origem).copy(destino);
    } else {
      await File(destino).writeAsString(texto ?? '');
    }
    return destino;
  }

  /// Lista de demonstração (só no modo debug): streams públicos de teste.
  Future<ListaConfig> criarListaDemo() async {
    final texto = await rootBundle.loadString(AppConst.demoM3u);
    final caminho = await guardarArquivo(texto: texto);
    return ListaConfig(
      id: 'u-${const Uuid().v4()}',
      nome: 'Lista de demonstração',
      tipo: TipoLista.arquivo,
      origem: OrigemLista.usuario,
      caminhoArquivo: caminho,
    );
  }
}

final listasProvider = NotifierProvider<ListasController, EstadoListas>(ListasController.new);

/// O painel pediu para atualizar a lista ("Atualizar" muda só `atualizado_em`)?
/// Só compara quando as duas datas existem (evita baixar tudo de novo à toa).
bool listaAtualizadaPeloPainel(ListaConfig antes, ListaConfig depois) {
  final a = antes.atualizadoEm;
  final d = depois.atualizadoEm;
  return a != null && d != null && !a.isAtSameMomentAs(d);
}

final listaAtivaProvider = Provider<ListaConfig?>((ref) => ref.watch(listasProvider).ativa);

// ---------------------------------------------------------------------------
// Sincronização
// ---------------------------------------------------------------------------

class EstadoSync {
  const EstadoSync({
    this.listaId,
    this.rodando = false,
    this.progresso,
    this.erro,
    this.versao = 0,
  });
  final String? listaId;
  final bool rodando;
  final ProgressoSync? progresso;
  final String? erro;

  /// Aumenta a cada catálogo novo gravado (as telas recarregam).
  final int versao;

  EstadoSync copyWith({
    String? listaId,
    bool? rodando,
    ProgressoSync? progresso,
    String? erro,
    bool limparErro = false,
    int? versao,
  }) => EstadoSync(
    listaId: listaId ?? this.listaId,
    rodando: rodando ?? this.rodando,
    progresso: progresso ?? this.progresso,
    erro: limparErro ? null : (erro ?? this.erro),
    versao: versao ?? this.versao,
  );
}

class SyncController extends Notifier<EstadoSync> {
  static const _validade = Duration(hours: 24);
  static const _validadeEpg = Duration(hours: 12);

  @override
  EstadoSync build() => const EstadoSync();

  /// Sincroniza se necessário (mais de 24 h ou nunca) ou se [forcar].
  final _emAndamento = <String>{};
  final _baixando = <String, ListaConfig>{};
  final _depois = <String, ListaConfig>{};

  Future<void> sincronizar(ListaConfig lista, {bool forcar = false}) async {
    if (!_emAndamento.add(lista.id)) {
      // Já está baixando esta lista. Se o conteúdo mudou no meio, baixa de novo
      // no fim: o que está vindo é da lista antiga.
      if (forcar && !(_baixando[lista.id]?.mesmaFonte(lista) ?? true)) _depois[lista.id] = lista;
      return;
    }
    try {
      ListaConfig? atual = lista;
      var forcarAtual = forcar;
      while (atual != null) {
        _baixando[atual.id] = atual;
        await _sincronizar(atual, forcar: forcarAtual);
        atual = _depois.remove(lista.id);
        forcarAtual = true;
      }
    } finally {
      _baixando.remove(lista.id);
      _emAndamento.remove(lista.id);
    }
  }

  Future<void> _sincronizar(ListaConfig lista, {required bool forcar}) async {
    final repo = ref.read(catalogoRepositoryProvider);
    final info = await repo.sync(lista.id);
    final ultima = info?.ultimaAtualizacao;
    final vencida = ultima == null ||
        DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ultima)) > _validade;
    final prefsLista = ref.read(prefsDaListaProvider);
    final marca = prefsLista.fonteMudou(lista.id);
    if (!forcar && !vencida && marca == null) {
      // Catálogo em dia; o guia vence antes (12 h).
      final epg = info?.ultimoEpg;
      if (epg == null ||
          DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(epg)) > _validadeEpg) {
        unawaited(atualizarEpg(lista));
      }
      return;
    }
    state = EstadoSync(listaId: lista.id, rodando: true, versao: state.versao);
    try {
      if (marca != null) await prefsLista.guardarAntesDaTroca(lista.id);
      await for (final pg in ref.read(sincronizadorProvider).sincronizar(lista, fonteMudou: marca != null)) {
        state = state.copyWith(progresso: pg);
        if (pg.etapa == EtapaSync.guia) {
          await prefsLista.limparFonteMudou(lista.id, marca);
          if (await prefsLista.religarBloqueadas(lista.id, trocou: marca != null)) ref.invalidate(parentalProvider);
          // O catálogo já foi gravado: as telas podem recarregar.
          state = state.copyWith(versao: state.versao + 1);
        }
      }
      state = state.copyWith(rodando: false, versao: state.versao + 1, limparErro: true);
    } catch (e) {
      state = state.copyWith(rodando: false, erro: mensagemAmigavel(e));
    }
  }

  Future<void> atualizarEpg(ListaConfig lista) async {
    try {
      await ref.read(sincronizadorProvider).atualizarEpg(lista);
      state = state.copyWith(versao: state.versao + 1);
    } catch (_) {}
  }

  void limparErro() => state = state.copyWith(limparErro: true);
}

final syncProvider = NotifierProvider<SyncController, EstadoSync>(SyncController.new);

/// A lista ativa já tem catálogo gravado?
final catalogoProntoProvider = FutureProvider<bool>((ref) async {
  final lista = ref.watch(listaAtivaProvider);
  ref.watch(syncProvider.select((s) => s.versao));
  if (lista == null) return false;
  final info = await ref.read(catalogoRepositoryProvider).sync(lista.id);
  return info?.ultimaAtualizacao != null;
});

/// Enquanto o app está aberto, atualiza a lista ativa quando ela passa de
/// 24 h (e o guia, de 12 h) — sem bloquear a tela.
final sincronizacaoAutomaticaProvider = Provider<void>((ref) {
  ref.listen<ListaConfig?>(listaAtivaProvider, (_, lista) {
    if (lista == null) return;
    Future.microtask(() => ref.read(syncProvider.notifier).sincronizar(lista));
  }, fireImmediately: true);
});
