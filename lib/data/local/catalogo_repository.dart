import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/utils/texto.dart';
import '../../features/player/logica_vod.dart';
import '../iptv/modelos.dart';
import 'database.dart';

/// Acesso ao catálogo local e aos dados pessoais (favoritos, progresso...).
class CatalogoRepository {
  CatalogoRepository(this.db);
  final AppDatabase db;

  static const _lote = 1000;

  int get _agora => DateTime.now().millisecondsSinceEpoch;

  // -------------------------------------------------------------------------
  // Gravação do catálogo
  // -------------------------------------------------------------------------

  /// Troca todo o catálogo da lista. [progresso] recebe de 0 a 1.
  Future<void> substituirCatalogo(
    String listaId,
    Catalogo c, {
    void Function(double fracao)? progresso,
  }) async {
    final total = (c.categorias.length +
            c.canais.length +
            c.filmes.length +
            c.series.length +
            c.episodios.length)
        .clamp(1, 1 << 31);
    var feitos = 0;
    void avancar(int n) {
      feitos += n;
      progresso?.call(feitos / total);
    }

    await db.transaction(() async {
      for (final t in ['categorias', 'canais', 'filmes', 'series', 'episodios']) {
        await db.customStatement('DELETE FROM $t WHERE lista_id = ?', [listaId]);
      }

      Future<void> emLotes<T>(List<T> itens, void Function(Batch b, List<T> parte) f) async {
        for (var i = 0; i < itens.length; i += _lote) {
          final parte = itens.sublist(i, (i + _lote).clamp(0, itens.length));
          await db.batch((b) => f(b, parte));
          avancar(parte.length);
        }
      }

      await emLotes(c.categorias, (b, p) {
        b.insertAll(db.categorias, [
          for (final x in p)
            CategoriasCompanion.insert(
              listaId: listaId,
              tipo: x.tipo.codigo,
              extId: x.id,
              nome: x.nome,
              ordem: Value(x.ordem),
              adulto: Value(pareceAdulto(x.nome, AppConst.palavrasAdulto)),
            ),
        ]);
      });
      await emLotes(c.canais, (b, p) {
        b.insertAll(db.canais, [
          for (final x in p)
            CanaisCompanion.insert(
              listaId: listaId,
              extId: x.id,
              nome: x.nome,
              nomeNorm: normalizar(x.nome),
              numero: Value(x.numero),
              logo: Value(x.logo),
              categoriaId: x.categoriaId,
              epgId: Value(x.epgId),
              epgChave: Value(x.epgId?.toLowerCase()),
              url: Value(x.url),
              userAgent: Value(x.userAgent),
              referrer: Value(x.referrer),
              catchup: Value(x.catchup),
              ordem: Value(x.ordem),
            ),
        ]);
      });
      await emLotes(c.filmes, (b, p) {
        b.insertAll(db.filmes, [
          for (final x in p)
            FilmesCompanion.insert(
              listaId: listaId,
              extId: x.id,
              nome: x.nome,
              nomeNorm: normalizar(x.nome),
              capa: Value(x.capa),
              categoriaId: x.categoriaId,
              nota: Value(x.nota),
              ano: Value(x.ano),
              extensao: Value(x.extensao),
              url: Value(x.url),
              adicionadoEm: Value(x.adicionadoEm),
              ordem: Value(x.ordem),
            ),
        ]);
      });
      await emLotes(c.series, (b, p) {
        b.insertAll(db.series, [
          for (final x in p)
            SeriesCompanion.insert(
              listaId: listaId,
              extId: x.id,
              nome: x.nome,
              nomeNorm: normalizar(x.nome),
              capa: Value(x.capa),
              categoriaId: x.categoriaId,
              nota: Value(x.nota),
              ano: Value(x.ano),
              sinopse: Value(x.sinopse),
              adicionadoEm: Value(x.adicionadoEm),
              ordem: Value(x.ordem),
            ),
        ]);
      });
      await emLotes(c.episodios, (b, p) {
        b.insertAll(db.episodios, [
          for (final x in p)
            EpisodiosCompanion.insert(
              listaId: listaId,
              serieExtId: x.serieId,
              extId: x.id,
              temporada: x.temporada,
              numero: x.numero,
              titulo: x.titulo,
              url: Value(x.url),
              capa: Value(x.capa),
              extensao: Value(x.extensao),
              duracaoSeg: Value(x.duracaoSeg),
            ),
        ]);
      });

      await db.into(db.syncInfo).insertOnConflictUpdate(
        SyncInfoCompanion.insert(
          listaId: listaId,
          ultimaAtualizacao: Value(_agora),
          totalCanais: Value(c.canais.length),
          totalFilmes: Value(c.filmes.length),
          totalSeries: Value(c.series.length),
          ignoradas: Value(c.ignoradas),
          epgUrl: Value(c.epgUrl),
        ),
      );
    });
  }

  /// Apaga tudo de uma lista (ao remover a lista).
  Future<void> apagarLista(String listaId) async {
    await db.transaction(() async {
      for (final t in [
        'categorias',
        'canais',
        'filmes',
        'series',
        'episodios',
        'programas_epg',
        'progressos',
        'favoritos',
        'canais_recentes',
        'sync_info',
        'marcacoes',
      ]) {
        await db.customStatement('DELETE FROM $t WHERE lista_id = ?', [listaId]);
      }
    });
  }

  Future<SyncRow?> sync(String listaId) =>
      (db.select(db.syncInfo)..where((s) => s.listaId.equals(listaId))).getSingleOrNull();

  // -------------------------------------------------------------------------
  // Consultas do catálogo
  // -------------------------------------------------------------------------

  Future<List<CategoriaRow>> categorias(String listaId, TipoConteudo tipo) =>
      (db.select(db.categorias)
            ..where((c) => c.listaId.equals(listaId) & c.tipo.equals(tipo.codigo))
            ..orderBy([(c) => OrderingTerm.asc(c.ordem)]))
          .get();

  /// Ids de categorias bloqueadas (controle parental) — inclui adultas, se pedido.
  Future<Set<String>> categoriasBloqueadas(
    String listaId,
    TipoConteudo tipo, {
    required Set<String> marcadas,
    required bool bloquearAdulto,
  }) async {
    final cats = await categorias(listaId, tipo);
    return {
      for (final c in cats)
        if (marcadas.contains('${tipo.codigo}:${c.extId}') || (bloquearAdulto && c.adulto))
          c.extId,
    };
  }

  Future<List<CanalRow>> canais(
    String listaId, {
    String? categoriaId,
    Set<String> excluirCategorias = const {},
    int limite = 100000,
    int deslocamento = 0,
  }) {
    final q = db.select(db.canais)..where((c) => c.listaId.equals(listaId));
    if (categoriaId != null) q.where((c) => c.categoriaId.equals(categoriaId));
    if (excluirCategorias.isNotEmpty) {
      q.where((c) => c.categoriaId.isNotIn(excluirCategorias));
    }
    q
      ..orderBy([(c) => OrderingTerm.asc(c.ordem)])
      ..limit(limite, offset: deslocamento);
    return q.get();
  }

  /// Quantos canais há em cada categoria (para "Todos 16", "Notícias 2").
  Future<Map<String, int>> contagemCanaisPorCategoria(String listaId) async {
    final r = await db
        .customSelect('SELECT categoria_id AS c, COUNT(*) AS n FROM canais WHERE lista_id = ? GROUP BY categoria_id',
            variables: [Variable(listaId)])
        .get();
    return {for (final l in r) l.read<String>('c'): l.read<int>('n')};
  }

  Future<CanalRow?> canalPorNumero(String listaId, int numero) =>
      (db.select(db.canais)
            ..where((c) => c.listaId.equals(listaId) & c.numero.equals(numero))
            ..limit(1))
          .getSingleOrNull();

  Future<List<CanalRow>> canaisPorIds(String listaId, List<String> ids) async {
    if (ids.isEmpty) return [];
    final r = await (db.select(db.canais)
          ..where((c) => c.listaId.equals(listaId) & c.extId.isIn(ids)))
        .get();
    final pos = {for (var i = 0; i < ids.length; i++) ids[i]: i};
    r.sort((a, b) => (pos[a.extId] ?? 0).compareTo(pos[b.extId] ?? 0));
    return r;
  }

  Future<List<FilmeRow>> filmes(
    String listaId, {
    String? categoriaId,
    Set<String> excluirCategorias = const {},
    int limite = 60,
    int deslocamento = 0,
    bool recentes = false,
    /// `az` (nome) ou `nota` (maior primeiro). Vazio = ordem da lista.
    String ordenar = '',
  }) {
    final q = db.select(db.filmes)..where((f) => f.listaId.equals(listaId));
    if (categoriaId != null) q.where((f) => f.categoriaId.equals(categoriaId));
    if (excluirCategorias.isNotEmpty) {
      q.where((f) => f.categoriaId.isNotIn(excluirCategorias));
    }
    q
      ..orderBy([
        if (ordenar == 'az') (f) => OrderingTerm.asc(f.nomeNorm),
        if (ordenar == 'nota') (f) => OrderingTerm(expression: f.nota, mode: OrderingMode.desc, nulls: NullsOrder.last),
        if (recentes) (f) => OrderingTerm.desc(f.adicionadoEm),
        if (recentes) (f) => OrderingTerm.desc(f.ordem),
        if (!recentes) (f) => OrderingTerm.asc(f.ordem),
      ])
      ..limit(limite, offset: deslocamento);
    return q.get();
  }

  Future<FilmeRow?> filme(String listaId, String extId) =>
      (db.select(db.filmes)
            ..where((f) => f.listaId.equals(listaId) & f.extId.equals(extId))
            ..limit(1))
          .getSingleOrNull();

  Future<List<FilmeRow>> filmesPorIds(String listaId, List<String> ids) async {
    if (ids.isEmpty) return [];
    return (db.select(db.filmes)..where((f) => f.listaId.equals(listaId) & f.extId.isIn(ids)))
        .get();
  }

  Future<List<SerieRow>> series(
    String listaId, {
    String? categoriaId,
    Set<String> excluirCategorias = const {},
    int limite = 60,
    int deslocamento = 0,
    bool recentes = false,
    /// `az` (nome) ou `nota` (maior primeiro). Vazio = ordem da lista.
    String ordenar = '',
  }) {
    final q = db.select(db.series)..where((s) => s.listaId.equals(listaId));
    if (categoriaId != null) q.where((s) => s.categoriaId.equals(categoriaId));
    if (excluirCategorias.isNotEmpty) {
      q.where((s) => s.categoriaId.isNotIn(excluirCategorias));
    }
    q
      ..orderBy([
        if (ordenar == 'az') (s) => OrderingTerm.asc(s.nomeNorm),
        if (ordenar == 'nota') (s) => OrderingTerm(expression: s.nota, mode: OrderingMode.desc, nulls: NullsOrder.last),
        if (recentes) (s) => OrderingTerm.desc(s.adicionadoEm),
        if (recentes) (s) => OrderingTerm.desc(s.ordem),
        if (!recentes) (s) => OrderingTerm.asc(s.ordem),
      ])
      ..limit(limite, offset: deslocamento);
    return q.get();
  }

  Future<SerieRow?> serie(String listaId, String extId) =>
      (db.select(db.series)
            ..where((s) => s.listaId.equals(listaId) & s.extId.equals(extId))
            ..limit(1))
          .getSingleOrNull();

  Future<List<SerieRow>> seriesPorIds(String listaId, List<String> ids) async {
    if (ids.isEmpty) return [];
    return (db.select(db.series)..where((s) => s.listaId.equals(listaId) & s.extId.isIn(ids)))
        .get();
  }

  Future<List<EpisodioRow>> episodios(String listaId, String serieExtId) =>
      (db.select(db.episodios)
            ..where((e) => e.listaId.equals(listaId) & e.serieExtId.equals(serieExtId))
            ..orderBy([
              (e) => OrderingTerm.asc(e.temporada),
              (e) => OrderingTerm.asc(e.numero),
            ]))
          .get();

  /// Item aleatório com capa (destaque da tela inicial).
  Future<Object?> destaqueAleatorio(String listaId, {Set<String> excluirFilmes = const {}, Set<String> excluirSeries = const {}}) async {
    final f = await db
        .customSelect(
          'SELECT ext_id FROM filmes WHERE lista_id = ? AND capa IS NOT NULL AND capa <> \'\' '
          '${excluirFilmes.isEmpty ? '' : 'AND categoria_id NOT IN (${List.filled(excluirFilmes.length, '?').join(',')})'} '
          'ORDER BY RANDOM() LIMIT 1',
          variables: [Variable(listaId), for (final e in excluirFilmes) Variable(e)],
        )
        .getSingleOrNull();
    final s = await db
        .customSelect(
          'SELECT ext_id FROM series WHERE lista_id = ? AND capa IS NOT NULL AND capa <> \'\' '
          '${excluirSeries.isEmpty ? '' : 'AND categoria_id NOT IN (${List.filled(excluirSeries.length, '?').join(',')})'} '
          'ORDER BY RANDOM() LIMIT 1',
          variables: [Variable(listaId), for (final e in excluirSeries) Variable(e)],
        )
        .getSingleOrNull();
    final escolhas = <Object>[];
    if (f != null) {
      final r = await filme(listaId, f.read<String>('ext_id'));
      if (r != null) escolhas.add(r);
    }
    if (s != null) {
      final r = await serie(listaId, s.read<String>('ext_id'));
      if (r != null) escolhas.add(r);
    }
    if (escolhas.isEmpty) return null;
    escolhas.shuffle();
    return escolhas.first;
  }

  // -------------------------------------------------------------------------
  // Busca unificada (sem acentos/maiúsculas)
  // -------------------------------------------------------------------------

  Future<({List<CanalRow> canais, List<FilmeRow> filmes, List<SerieRow> series})> buscar(
    String listaId,
    String termo, {
    int limite = 40,
    Set<String> excluirCanais = const {},
    Set<String> excluirFilmes = const {},
    Set<String> excluirSeries = const {},
    bool canais = true,
    bool filmes = true,
    bool series = true,
  }) async {
    final t = normalizar(termo);
    if (t.isEmpty) return (canais: <CanalRow>[], filmes: <FilmeRow>[], series: <SerieRow>[]);
    final padrao = '%${t.replaceAll('%', '')}%';
    final rCanais = !canais ? <CanalRow>[] : await (db.select(db.canais)
          ..where((c) =>
              c.listaId.equals(listaId) &
              c.nomeNorm.like(padrao) &
              (excluirCanais.isEmpty ? const Constant(true) : c.categoriaId.isNotIn(excluirCanais)))
          ..orderBy([(c) => OrderingTerm.asc(c.ordem)])
          ..limit(limite))
        .get();
    final rFilmes = !filmes ? <FilmeRow>[] : await (db.select(db.filmes)
          ..where((f) =>
              f.listaId.equals(listaId) &
              f.nomeNorm.like(padrao) &
              (excluirFilmes.isEmpty ? const Constant(true) : f.categoriaId.isNotIn(excluirFilmes)))
          ..orderBy([(f) => OrderingTerm.asc(f.ordem)])
          ..limit(limite))
        .get();
    final rSeries = !series ? <SerieRow>[] : await (db.select(db.series)
          ..where((s) =>
              s.listaId.equals(listaId) &
              s.nomeNorm.like(padrao) &
              (excluirSeries.isEmpty ? const Constant(true) : s.categoriaId.isNotIn(excluirSeries)))
          ..orderBy([(s) => OrderingTerm.asc(s.ordem)])
          ..limit(limite))
        .get();
    return (canais: rCanais, filmes: rFilmes, series: rSeries);
  }

  // -------------------------------------------------------------------------
  // Favoritos
  // -------------------------------------------------------------------------

  Future<bool> ehFavorito(String listaId, String tipo, String extId) async =>
      await (db.select(db.favoritos)
            ..where((f) => f.listaId.equals(listaId) & f.tipo.equals(tipo) & f.extId.equals(extId)))
          .getSingleOrNull() !=
      null;

  /// Alterna o favorito. Retorna `true` se ficou favorito.
  Future<bool> alternarFavorito(String listaId, String tipo, String extId) async {
    if (await ehFavorito(listaId, tipo, extId)) {
      await (db.delete(db.favoritos)
            ..where((f) => f.listaId.equals(listaId) & f.tipo.equals(tipo) & f.extId.equals(extId)))
          .go();
      return false;
    }
    await db.into(db.favoritos).insertOnConflictUpdate(
      FavoritosCompanion.insert(listaId: listaId, tipo: tipo, extId: extId, adicionadoEm: _agora),
    );
    return true;
  }

  Future<List<String>> favoritos(String listaId, String tipo) async {
    final r = await (db.select(db.favoritos)
          ..where((f) => f.listaId.equals(listaId) & f.tipo.equals(tipo))
          ..orderBy([(f) => OrderingTerm.desc(f.adicionadoEm)]))
        .get();
    return r.map((e) => e.extId).toList();
  }

  Stream<int> observarFavoritos(String listaId) =>
      (db.select(db.favoritos)..where((f) => f.listaId.equals(listaId)))
          .watch()
          .map((l) => l.length);

  // -------------------------------------------------------------------------
  // Canais recentes
  // -------------------------------------------------------------------------

  Future<void> registrarCanalRecente(String listaId, String extId) async {
    await db.into(db.canaisRecentes).insertOnConflictUpdate(
      CanaisRecentesCompanion.insert(listaId: listaId, extId: extId, assistidoEm: _agora),
    );
    // Mantém só os 30 mais recentes
    await db.customStatement(
      'DELETE FROM canais_recentes WHERE lista_id = ? AND ext_id NOT IN '
      '(SELECT ext_id FROM canais_recentes WHERE lista_id = ? ORDER BY assistido_em DESC LIMIT 30)',
      [listaId, listaId],
    );
  }

  Future<List<String>> canaisRecentes(String listaId, {int limite = 20}) async {
    final r = await (db.select(db.canaisRecentes)
          ..where((c) => c.listaId.equals(listaId))
          ..orderBy([(c) => OrderingTerm.desc(c.assistidoEm)])
          ..limit(limite))
        .get();
    return r.map((e) => e.extId).toList();
  }

  // -------------------------------------------------------------------------
  // Progresso / continuar assistindo
  // -------------------------------------------------------------------------

  Future<void> salvarProgresso({
    required String listaId,
    required String chave,
    required String tipo,
    required String titulo,
    String? capa,
    required Duration posicao,
    required Duration duracao,
    Map<String, Object?>? extra,
    bool? concluido,
  }) async {
    concluido ??= duracao.inSeconds > 0 && posicao.inMilliseconds >= duracao.inMilliseconds * 0.95;
    await db.into(db.progressos).insertOnConflictUpdate(
      ProgressosCompanion.insert(
        listaId: listaId,
        chave: chave,
        tipo: tipo,
        titulo: titulo,
        capa: Value(capa),
        posicaoMs: Value(posicao.inMilliseconds),
        duracaoMs: Value(duracao.inMilliseconds),
        concluido: Value(concluido),
        atualizadoEm: _agora,
        extra: Value(extra == null ? null : jsonEncode(extra)),
      ),
    );
  }

  Future<ProgressoRow?> progresso(String listaId, String chave) =>
      (db.select(db.progressos)
            ..where((p) => p.listaId.equals(listaId) & p.chave.equals(chave)))
          .getSingleOrNull();

  Future<Map<String, ProgressoRow>> progressosPorChaves(String listaId, List<String> chaves) async {
    if (chaves.isEmpty) return {};
    final r = await (db.select(db.progressos)
          ..where((p) => p.listaId.equals(listaId) & p.chave.isIn(chaves)))
        .get();
    return {for (final p in r) p.chave: p};
  }

  /// "Continuar assistindo" no estilo Netflix: filmes começados e não
  /// concluídos; de cada série, só o registro mais recente (que aponta para o
  /// próximo episódio quando o anterior foi concluído).
  Future<List<ProgressoRow>> continuarAssistindo(String listaId, {int limite = 20}) async {
    final linhas = await (db.select(db.progressos)
          ..where((p) => p.listaId.equals(listaId) & p.tipo.isIn(['filme', 'episodio']))
          ..orderBy([(p) => OrderingTerm.desc(p.atualizadoEm)])
          ..limit(300))
        .get();
    return selecionarContinuar(linhas, itemProgressoDe, limite: limite);
  }

  static ItemProgresso itemProgressoDe(ProgressoRow p) {
    Map<String, dynamic> extra = const {};
    try {
      if (p.extra != null) extra = jsonDecode(p.extra!) as Map<String, dynamic>;
    } catch (_) {}
    return ItemProgresso(
      chave: p.chave,
      tipo: p.tipo,
      concluido: p.concluido,
      posicaoMs: p.posicaoMs,
      atualizadoEm: p.atualizadoEm,
      serieId: extra['serieId']?.toString(),
      proximoDaSerie: extra['proximoDaSerie'] == true,
    );
  }

  /// Ao concluir um episódio: o "Continuar assistindo" da série passa a
  /// apontar para o próximo, do início (sem apagar progresso real dele).
  Future<void> apontarProximoEpisodio({
    required String listaId,
    required String chave,
    required String titulo,
    String? capa,
    required Map<String, Object?> extra,
  }) async {
    final atual = await progresso(listaId, chave);
    if (atual != null && atual.posicaoMs > 0 && !atual.concluido) {
      // Já começado: só sobe para o topo.
      await (db.update(db.progressos)..where((p) => p.listaId.equals(listaId) & p.chave.equals(chave)))
          .write(ProgressosCompanion(atualizadoEm: Value(_agora + 1)));
      return;
    }
    await db.into(db.progressos).insertOnConflictUpdate(
      ProgressosCompanion.insert(
        listaId: listaId,
        chave: chave,
        tipo: 'episodio',
        titulo: titulo,
        capa: Value(capa),
        posicaoMs: const Value(0),
        duracaoMs: const Value(0),
        concluido: const Value(false),
        atualizadoEm: _agora + 1,
        extra: Value(jsonEncode({...extra, 'proximoDaSerie': true})),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Marcações aprendidas (abertura, resumo, créditos)
  // -------------------------------------------------------------------------

  Future<List<Object?>> amostras(String listaId, String chave, String tipo) async {
    final r = await (db.select(db.marcacoes)
          ..where((m) => m.listaId.equals(listaId) & m.chave.equals(chave) & m.tipo.equals(tipo)))
        .getSingleOrNull();
    if (r == null) return const [];
    try {
      final j = jsonDecode(r.amostras);
      return j is List ? j : const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> salvarAmostras(String listaId, String chave, String tipo, List<Object?> amostras) =>
      db.into(db.marcacoes).insertOnConflictUpdate(
        MarcacoesCompanion.insert(
          listaId: listaId,
          chave: chave,
          tipo: tipo,
          amostras: jsonEncode(amostras),
          atualizadoEm: _agora,
        ),
      );

  /// "Apagar aberturas aprendidas".
  Future<int> apagarMarcacoes(String listaId, {List<String> tipos = const ['abertura', 'resumo']}) =>
      (db.delete(db.marcacoes)..where((m) => m.listaId.equals(listaId) & m.tipo.isIn(tipos))).go();

  Future<void> removerProgresso(String listaId, String chave) =>
      (db.delete(db.progressos)..where((p) => p.listaId.equals(listaId) & p.chave.equals(chave)))
          .go();

  // -------------------------------------------------------------------------
  // EPG
  // -------------------------------------------------------------------------

  Future<void> substituirEpg(
    String listaId,
    List<ProgramaEpg> programas,
    Map<String, String> canaisPorNome,
  ) async {
    await db.transaction(() async {
      await db.customStatement('DELETE FROM programas_epg WHERE lista_id = ?', [listaId]);
      for (var i = 0; i < programas.length; i += _lote) {
        final parte = programas.sublist(i, (i + _lote).clamp(0, programas.length));
        await db.batch((b) {
          b.insertAll(db.programasEpg, [
            for (final p in parte)
              ProgramasEpgCompanion.insert(
                listaId: listaId,
                canalChave: p.canalId,
                inicio: p.inicio.millisecondsSinceEpoch,
                fim: p.fim.millisecondsSinceEpoch,
                titulo: p.titulo,
                descricao: Value(p.descricao),
              ),
          ]);
        });
      }
      // Canais sem tvg-id: liga pelo nome normalizado.
      if (canaisPorNome.isNotEmpty) {
        final semId = await (db.select(db.canais)
              ..where((c) => c.listaId.equals(listaId) & c.epgId.isNull()))
            .get();
        await db.batch((b) {
          for (final c in semId) {
            final chave = canaisPorNome[c.nomeNorm] ??
                canaisPorNome[c.nomeNorm.replaceAll(RegExp(r'\s*(fhd|hd|sd|4k|uhd|h265)$'), '')];
            if (chave != null) {
              b.update(db.canais, CanaisCompanion(epgChave: Value(chave)),
                  where: (t) => t.id.equals(c.id));
            }
          }
        });
      }
      await db.customStatement(
        'UPDATE sync_info SET ultimo_epg = ? WHERE lista_id = ?',
        [_agora, listaId],
      );
    });
  }

  /// Programas de vários canais numa janela de tempo.
  Future<Map<String, List<ProgramaEpg>>> programas(
    String listaId,
    List<String> chaves, {
    required DateTime de,
    required DateTime ate,
  }) async {
    final validas = chaves.where((c) => c.isNotEmpty).toSet().toList();
    if (validas.isEmpty) return {};
    final r = await (db.select(db.programasEpg)
          ..where((p) =>
              p.listaId.equals(listaId) &
              p.canalChave.isIn(validas) &
              p.fim.isBiggerThanValue(de.millisecondsSinceEpoch) &
              p.inicio.isSmallerThanValue(ate.millisecondsSinceEpoch))
          ..orderBy([(p) => OrderingTerm.asc(p.inicio)]))
        .get();
    final m = <String, List<ProgramaEpg>>{};
    for (final p in r) {
      (m[p.canalChave] ??= []).add(
        ProgramaEpg(
          canalId: p.canalChave,
          inicio: DateTime.fromMillisecondsSinceEpoch(p.inicio, isUtc: true),
          fim: DateTime.fromMillisecondsSinceEpoch(p.fim, isUtc: true),
          titulo: p.titulo,
          descricao: p.descricao,
        ),
      );
    }
    return m;
  }

  /// Agora e próximo de um canal.
  Future<({ProgramaEpg? agora, ProgramaEpg? proximo})> agoraProximo(
    String listaId,
    String? chave,
  ) async {
    if (chave == null || chave.isEmpty) return (agora: null, proximo: null);
    final agora = DateTime.now().toUtc();
    final m = await programas(listaId, [chave], de: agora, ate: agora.add(const Duration(hours: 12)));
    final l = m[chave] ?? const [];
    ProgramaEpg? a;
    ProgramaEpg? p;
    for (final x in l) {
      if (x.emExibicao(agora)) {
        a = x;
      } else if (x.inicio.isAfter(agora)) {
        p ??= x;
      }
    }
    return (agora: a, proximo: p);
  }

  Future<bool> temEpg(String listaId) async {
    final r = await db
        .customSelect('SELECT 1 FROM programas_epg WHERE lista_id = ? LIMIT 1',
            variables: [Variable(listaId)])
        .getSingleOrNull();
    return r != null;
  }
}

final catalogoRepositoryProvider = Provider<CatalogoRepository>(
  (ref) => CatalogoRepository(ref.watch(databaseProvider)),
);
