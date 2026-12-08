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
import '../../data/iptv/sincronizador.dart';
import '../../data/local/catalogo_repository.dart';
import '../../data/local/listas_store.dart';
import '../../data/local/preferences.dart';
import '../../data/supabase/acesso_controller.dart';
import '../../data/supabase/auth_repository.dart';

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
  const EstadoListas({this.listas = const [], this.ativaId, this.carregado = false});
  final List<ListaConfig> listas;
  final String? ativaId;
  final bool carregado;

  ListaConfig? get ativa {
    for (final l in listas) {
      if (l.id == ativaId) return l;
    }
    return null;
  }
}

/// Listas do usuário + listas enviadas pelo administrador.
class ListasController extends Notifier<EstadoListas> {
  static const _chaveAtiva = 'lista.ativa';
  StreamSubscription<String>? _sub;

  ListasStore get _store => ref.read(listasStoreProvider);

  @override
  EstadoListas build() {
    _sub = ref.read(eventosTempoRealProvider).stream.listen((tabela) {
      if (tabela == 'listas') recarregarAdmin();
      if (tabela == eventoContaRemovida) limparDaConta();
    });
    ref.onDispose(() => _sub?.cancel());
    // Quando o acesso for liberado (login), busca as listas do admin.
    ref.listen(acessoProvider.select((a) => a.info?.usuario), (antes, depois) {
      if (depois != null && antes != depois) recarregarAdmin();
    });
    Future.microtask(_carregar);
    return const EstadoListas();
  }

  Future<void> _carregar() async {
    final proprias = await _store.listasDoUsuario();
    final admin = await _store.listasDoAdminEmCache();
    _publicar([...admin, ...proprias]);
    await recarregarAdmin();
  }

  void _publicar(List<ListaConfig> listas) {
    final prefs = ref.read(sharedPrefsProvider);
    var ativa = prefs.getString(_chaveAtiva);
    if (ativa == null || !listas.any((l) => l.id == ativa)) {
      // Prioridade: lista do admin; senão a primeira própria.
      ativa = listas.isEmpty ? null : listas.first.id;
      if (ativa == null) {
        prefs.remove(_chaveAtiva);
      } else {
        prefs.setString(_chaveAtiva, ativa);
      }
    }
    state = EstadoListas(listas: listas, ativaId: ativa, carregado: true);
  }

  /// Busca as listas que o administrador vinculou ao usuário.
  Future<void> recarregarAdmin() async {
    final sb = ref.read(supabaseProvider);
    final uid = sb?.auth.currentUser?.id;
    if (sb == null || uid == null) return;
    try {
      final linhas = await sb
          .from('listas')
          .select()
          .eq('usuario_id', uid)
          .eq('ativo', true)
          .order('atualizado_em')
          .timeout(const Duration(seconds: 15));
      final antigas = {for (final l in state.listas.where((l) => l.doAdmin)) l.id: l};
      final admin = linhas
          .map((m) => ListaConfig.doSupabase(Map<String, dynamic>.from(m)))
          .whereType<ListaConfig>()
          .map((l) {
            // Mantém o que a conexão já descobriu (UA e endereço final).
            final a = antigas[l.id];
            return a != null && a.mesmaFonte(l)
                ? l.comConexao(ua: a.uaDetectado, base: a.baseDetectada).comUserAgentManual(a.userAgentManual)
                : l;
          })
          .toList();
      await _store.salvarListasDoAdmin(admin);
      final proprias = state.listas.where((l) => !l.doAdmin).toList();
      // Remove o catálogo das listas do admin que sumiram.
      for (final id in antigas.keys) {
        if (!admin.any((a) => a.id == id)) {
          await ref.read(catalogoRepositoryProvider).apagarLista(id);
        }
      }
      _publicar([...admin, ...proprias]);
      // Lista do admin alterada (servidor/usuário/senha): baixa de novo.
      final ativa = state.ativa;
      if (ativa != null && ativa.doAdmin) {
        final antes = antigas[ativa.id];
        if (antes != null && !antes.mesmaFonte(ativa)) {
          ref.read(syncProvider.notifier).sincronizar(ativa, forcar: true);
        } else if (antes != null && listaAtualizadaPeloPainel(antes, ativa)) {
          // "Atualizar" no painel (`listas.atualizado_em`): baixa de novo em
          // segundo plano, sem tirar a pessoa da tela nem parar o player.
          unawaited(_atualizarEmSegundoPlano(ativa));
        }
      }
    } catch (_) {
      // Sem internet: segue com a cópia local.
    }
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
    await _store.salvarListasDoAdmin(const []);
    await _store.salvarListasDoUsuario(const []);
    await ref.read(sharedPrefsProvider).remove(_chaveAtiva);
    state = const EstadoListas(carregado: true);
  }

  Future<void> definirAtiva(String id) async {
    await ref.read(sharedPrefsProvider).setString(_chaveAtiva, id);
    state = EstadoListas(listas: state.listas, ativaId: id, carregado: true);
  }

  Future<ListaConfig> adicionar(ListaConfig nova, {bool ativar = true}) async {
    final proprias = state.listas.where((l) => !l.doAdmin).toList()..add(nova);
    await _store.salvarListasDoUsuario(proprias);
    final todas = [...state.listas.where((l) => l.doAdmin), ...proprias];
    state = EstadoListas(listas: todas, ativaId: state.ativaId, carregado: true);
    if (ativar || state.ativaId == null) await definirAtiva(nova.id);
    return nova;
  }

  Future<void> editar(ListaConfig editada) async {
    if (editada.doAdmin) throw const AppException('A lista enviada pelo administrador não pode ser editada.');
    final proprias = [
      for (final l in state.listas.where((l) => !l.doAdmin)) l.id == editada.id ? editada : l,
    ];
    await _store.salvarListasDoUsuario(proprias);
    state = EstadoListas(
      listas: [...state.listas.where((l) => l.doAdmin), ...proprias],
      ativaId: state.ativaId,
      carregado: true,
    );
  }

  /// Guarda o User-Agent e o endereço que funcionaram (sem republicar a tela
  /// se nada mudou).
  Future<void> salvarConexao(String id, {String? ua, String? base}) async {
    final alvo = state.listas.where((l) => l.id == id).firstOrNull;
    if (alvo == null || (alvo.uaDetectado == ua && alvo.baseDetectada == base)) return;
    final nova = alvo.comConexao(ua: ua, base: base);
    final todas = [for (final l in state.listas) l.id == id ? nova : l];
    if (nova.doAdmin) {
      await _store.salvarListasDoAdmin(todas.where((l) => l.doAdmin).toList());
    } else {
      await _store.salvarListasDoUsuario(todas.where((l) => !l.doAdmin).toList());
    }
    state = EstadoListas(listas: todas, ativaId: state.ativaId, carregado: true);
  }

  /// Escolhe o User-Agent da lista à mão (`null` = automático). Vale também
  /// para listas do administrador (é uma preferência deste aparelho).
  Future<void> definirUserAgent(String id, String? ua) async {
    final alvo = state.listas.where((l) => l.id == id).firstOrNull;
    if (alvo == null) return;
    final nova = alvo.comUserAgentManual(ua);
    final todas = [for (final l in state.listas) l.id == id ? nova : l];
    if (nova.doAdmin) {
      await _store.salvarListasDoAdmin(todas.where((l) => l.doAdmin).toList());
    } else {
      await _store.salvarListasDoUsuario(todas.where((l) => !l.doAdmin).toList());
    }
    state = EstadoListas(listas: todas, ativaId: state.ativaId, carregado: true);
  }

  Future<void> remover(String id) async {
    final alvo = state.listas.where((l) => l.id == id).firstOrNull;
    if (alvo == null) return;
    if (alvo.doAdmin) throw const AppException('A lista enviada pelo administrador não pode ser removida.');
    final proprias = state.listas.where((l) => !l.doAdmin && l.id != id).toList();
    await _store.salvarListasDoUsuario(proprias);
    await ref.read(catalogoRepositoryProvider).apagarLista(id);
    if (alvo.caminhoArquivo != null) {
      try {
        await File(alvo.caminhoArquivo!).delete();
      } catch (_) {}
    }
    _publicar([...state.listas.where((l) => l.doAdmin), ...proprias]);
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

  Future<void> sincronizar(ListaConfig lista, {bool forcar = false}) async {
    if (!_emAndamento.add(lista.id)) return; // já está atualizando esta lista
    try {
      await _sincronizar(lista, forcar: forcar);
    } finally {
      _emAndamento.remove(lista.id);
    }
  }

  Future<void> _sincronizar(ListaConfig lista, {required bool forcar}) async {
    final repo = ref.read(catalogoRepositoryProvider);
    final info = await repo.sync(lista.id);
    final ultima = info?.ultimaAtualizacao;
    final vencida = ultima == null ||
        DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ultima)) > _validade;
    if (!forcar && !vencida) {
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
      await for (final pg in ref.read(sincronizadorProvider).sincronizar(lista)) {
        state = state.copyWith(progresso: pg);
        if (pg.etapa == EtapaSync.guia) {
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
