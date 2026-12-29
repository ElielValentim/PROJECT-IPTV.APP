import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

part 'database.g.dart';

// ---------------------------------------------------------------------------
// Catálogo (separado por lista: coluna listaId)
// ---------------------------------------------------------------------------

@DataClassName('CategoriaRow')
@TableIndex(name: 'idx_categorias_lista_tipo', columns: {#listaId, #tipo})
class Categorias extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get listaId => text()();
  TextColumn get tipo => text()(); // live | movie | series
  TextColumn get extId => text()();
  TextColumn get nome => text()();
  IntColumn get ordem => integer().withDefault(const Constant(0))();
  BoolColumn get adulto => boolean().withDefault(const Constant(false))();
}

@DataClassName('CanalRow')
@TableIndex(name: 'idx_canais_categoria', columns: {#listaId, #categoriaId, #ordem})
@TableIndex(name: 'idx_canais_nome', columns: {#listaId, #nomeNorm})
@TableIndex(name: 'idx_canais_ext', columns: {#listaId, #extId})
@TableIndex(name: 'idx_canais_numero', columns: {#listaId, #numero})
class Canais extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get listaId => text()();
  TextColumn get extId => text()();
  TextColumn get nome => text()();
  TextColumn get nomeNorm => text()();
  IntColumn get numero => integer().nullable()();
  TextColumn get logo => text().nullable()();
  TextColumn get categoriaId => text()();
  TextColumn get epgId => text().nullable()();

  /// Chave usada para achar a programação (epgId ou ligação pelo nome).
  TextColumn get epgChave => text().nullable()();
  TextColumn get url => text().nullable()();
  TextColumn get userAgent => text().nullable()();
  TextColumn get referrer => text().nullable()();
  TextColumn get catchup => text().nullable()();
  IntColumn get ordem => integer().withDefault(const Constant(0))();
}

@DataClassName('FilmeRow')
@TableIndex(name: 'idx_filmes_categoria', columns: {#listaId, #categoriaId, #ordem})
@TableIndex(name: 'idx_filmes_nome', columns: {#listaId, #nomeNorm})
@TableIndex(name: 'idx_filmes_ext', columns: {#listaId, #extId})
@TableIndex(name: 'idx_filmes_adicionado', columns: {#listaId, #adicionadoEm})
class Filmes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get listaId => text()();
  TextColumn get extId => text()();
  TextColumn get nome => text()();
  TextColumn get nomeNorm => text()();
  TextColumn get capa => text().nullable()();
  TextColumn get categoriaId => text()();
  RealColumn get nota => real().nullable()();
  IntColumn get ano => integer().nullable()();
  TextColumn get extensao => text().nullable()();
  TextColumn get url => text().nullable()();
  IntColumn get adicionadoEm => integer().nullable()();
  IntColumn get ordem => integer().withDefault(const Constant(0))();
}

@DataClassName('SerieRow')
@TableIndex(name: 'idx_series_categoria', columns: {#listaId, #categoriaId, #ordem})
@TableIndex(name: 'idx_series_nome', columns: {#listaId, #nomeNorm})
@TableIndex(name: 'idx_series_ext', columns: {#listaId, #extId})
@TableIndex(name: 'idx_series_adicionado', columns: {#listaId, #adicionadoEm})
class Series extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get listaId => text()();
  TextColumn get extId => text()();
  TextColumn get nome => text()();
  TextColumn get nomeNorm => text()();
  TextColumn get capa => text().nullable()();
  TextColumn get categoriaId => text()();
  RealColumn get nota => real().nullable()();
  IntColumn get ano => integer().nullable()();
  TextColumn get sinopse => text().nullable()();
  IntColumn get adicionadoEm => integer().nullable()();
  IntColumn get ordem => integer().withDefault(const Constant(0))();
}

/// Episódios das listas M3U (no Xtream eles são buscados na hora).
@DataClassName('EpisodioRow')
@TableIndex(name: 'idx_episodios_serie', columns: {#listaId, #serieExtId})
class Episodios extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get listaId => text()();
  TextColumn get serieExtId => text()();
  TextColumn get extId => text()();
  IntColumn get temporada => integer()();
  IntColumn get numero => integer()();
  TextColumn get titulo => text()();
  TextColumn get url => text().nullable()();
  TextColumn get capa => text().nullable()();
  TextColumn get extensao => text().nullable()();
  IntColumn get duracaoSeg => integer().nullable()();
}

@DataClassName('ProgramaRow')
@TableIndex(name: 'idx_epg_canal', columns: {#listaId, #canalChave, #inicio})
@TableIndex(name: 'idx_epg_fim', columns: {#listaId, #fim})
class ProgramasEpg extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get listaId => text()();
  TextColumn get canalChave => text()();
  IntColumn get inicio => integer()(); // ms UTC
  IntColumn get fim => integer()(); // ms UTC
  TextColumn get titulo => text()();
  TextColumn get descricao => text().nullable()();
}

// ---------------------------------------------------------------------------
// Dados pessoais locais (por lista)
// ---------------------------------------------------------------------------

/// Continuar assistindo / histórico.
@DataClassName('ProgressoRow')
@TableIndex(name: 'idx_progresso_data', columns: {#listaId, #atualizadoEm})
class Progressos extends Table {
  TextColumn get listaId => text()();

  /// `filme:ID` | `ep:ID` | `canal:ID`
  TextColumn get chave => text()();
  TextColumn get tipo => text()(); // filme | episodio | canal
  TextColumn get titulo => text()();
  TextColumn get capa => text().nullable()();
  IntColumn get posicaoMs => integer().withDefault(const Constant(0))();
  IntColumn get duracaoMs => integer().withDefault(const Constant(0))();
  BoolColumn get concluido => boolean().withDefault(const Constant(false))();
  IntColumn get atualizadoEm => integer()();

  /// JSON com dados extras (série, temporada, episódio, extensão...).
  TextColumn get extra => text().nullable()();

  @override
  Set<Column> get primaryKey => {listaId, chave};
}

@DataClassName('FavoritoRow')
class Favoritos extends Table {
  TextColumn get listaId => text()();
  TextColumn get tipo => text()(); // canal | filme | serie
  TextColumn get extId => text()();
  IntColumn get adicionadoEm => integer()();

  @override
  Set<Column> get primaryKey => {listaId, tipo, extId};
}

@DataClassName('RecenteRow')
class CanaisRecentes extends Table {
  TextColumn get listaId => text()();
  TextColumn get extId => text()();
  IntColumn get assistidoEm => integer()();

  @override
  Set<Column> get primaryKey => {listaId, extId};
}

/// Situação da última atualização de cada lista.
@DataClassName('SyncRow')
class SyncInfo extends Table {
  TextColumn get listaId => text()();
  IntColumn get ultimaAtualizacao => integer().nullable()();
  IntColumn get ultimoEpg => integer().nullable()();
  IntColumn get totalCanais => integer().withDefault(const Constant(0))();
  IntColumn get totalFilmes => integer().withDefault(const Constant(0))();
  IntColumn get totalSeries => integer().withDefault(const Constant(0))();
  IntColumn get ignoradas => integer().withDefault(const Constant(0))();
  TextColumn get epgUrl => text().nullable()();

  @override
  Set<Column> get primaryKey => {listaId};
}

/// Marcações aprendidas com o usuário (abertura, resumo, créditos), por lista
/// e série. `amostras` é JSON com as 3 últimas. Pronto para sincronizar no
/// Supabase na Fase 2 (tabela `marcacoes_serie`).
@DataClassName('MarcacaoRow')
class Marcacoes extends Table {
  TextColumn get listaId => text()();

  /// `serie:<id>` ou `filmes` (créditos dos filmes da lista).
  TextColumn get chave => text()();

  /// abertura | resumo | creditos
  TextColumn get tipo => text()();
  TextColumn get amostras => text()();
  IntColumn get atualizadoEm => integer()();

  @override
  Set<Column> get primaryKey => {listaId, chave, tipo};
}

/// Nome e ano dos itens pessoais de uma lista que saiu ou mudou de conteúdo
/// (APP-10). É por aqui que favoritos e "Continuar assistindo" são achados na
/// lista nova. Nunca guarda endereço, usuário ou senha.
@DataClassName('ReferenciaRow')
class ReferenciasItens extends Table {
  /// `<listaId>#antiga-<momento>`
  TextColumn get listaId => text()();
  TextColumn get tipo => text()(); // canal | filme | serie
  TextColumn get extId => text()();
  TextColumn get nome => text()();
  IntColumn get ano => integer().nullable()();

  @override
  Set<Column> get primaryKey => {listaId, tipo, extId};
}

@DriftDatabase(
  tables: [
    Categorias,
    Canais,
    Filmes,
    Series,
    Episodios,
    ProgramasEpg,
    Progressos,
    Favoritos,
    CanaisRecentes,
    SyncInfo,
    Marcacoes,
    ReferenciasItens,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'vnexus_tv'));

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, de, para) async {
      if (de < 2) await m.createTable(marcacoes);
      if (de < 3) await m.createTable(referenciasItens);
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA journal_mode=WAL');
      await customStatement('PRAGMA synchronous=NORMAL');
    },
  );
}

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
