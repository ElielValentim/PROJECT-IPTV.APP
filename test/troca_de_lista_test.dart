import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/data/iptv/modelos.dart';
import 'package:vnexus_tv/data/local/catalogo_repository.dart';
import 'package:vnexus_tv/data/local/database.dart';
import 'package:vnexus_tv/data/local/nome_item.dart';

FilmeItem filme(String id, String nome, {int? ano}) => FilmeItem(id: id, nome: nome, categoriaId: 'c', ano: ano, extensao: 'mp4', capa: 'capa-$id');
SerieItem serie(String id, String nome, {int? ano}) => SerieItem(id: id, nome: nome, categoriaId: 'c', ano: ano, capa: 'capa-$id');
CanalItem canal(String id, String nome) => CanalItem(id: id, nome: nome, categoriaId: 'c');
EpisodioItem ep(String id, String s, int t, int n) => EpisodioItem(id: id, serieId: s, temporada: t, numero: n, titulo: 'E$n');

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('Reconhecer pelo nome', () {
    test('ignora qualidade, ano, acento e pontuação; legendado é outra cópia', () {
      expect(chaveNomeItem('Sing 2 (2021) [4K]'), 'sing 2');
      expect(chaveNomeItem('SING 2 - 2021'), 'sing 2');
      expect(chaveNomeItem('Você, de Novo! FHD'), chaveNomeItem('voce de novo'));
      expect(chaveNomeItem('Sing 2 [L]'), isNot(chaveNomeItem('Sing 2')));
      expect(chaveNomeItem('1917'), '1917');
      expect(chaveNomeItem('Blade Runner 2049'), 'blade runner 2049');
    });

    Map<String, String> casar(List<(String, String, int?)> de, List<FilmeItem> em) => casarPorNome(
      [for (final d in de) ItemProcurado(extId: d.$1, nome: d.$2, ano: d.$3)],
      em, id: (f) => f.id, nome: (f) => f.nome, ano: (f) => f.ano,
    );

    test('ano diferente nunca casa; ano desconhecido com dúvida não chuta', () {
      final novos = [filme('9', 'Duna', ano: 1984), filme('8', 'Duna (2021)')];
      expect(casar([('1', 'Duna', 2021)], novos), {'1': '8'});
      expect(casar([('1', 'Duna', 2000)], novos), isEmpty);
      expect(casar([('1', 'Duna', null)], novos), isEmpty);
      expect(casar([('1', 'Duna', null)], [novos.last]), {'1': '8'});
      expect(casar([('1', 'Sing', 2016)], [filme('2', 'Sing 2', ano: 2021)]), isEmpty);
    });

    test('nome com etiqueta na frente e nome idêntico primeiro', () {
      expect(casar([('1', 'Duna', 2021)], [filme('7', '[4K] Duna', ano: 2021), filme('8', 'Duna', ano: 2021)]), {'1': '8'});
      expect(casar([('1', 'Duna', 2021)], [filme('7', '[4K] Duna', ano: 2021)]), {'1': '7'});
    });
  });

  group('Troca de lista no mesmo id', () {
    late AppDatabase db;
    late CatalogoRepository r;
    const l = 'admin-abc';
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      r = CatalogoRepository(db);
    });
    tearDown(() => db.close());

    final antiga = Catalogo(
      canais: [canal('10', 'Canal Um HD'), canal('11', 'Canal Dois')],
      filmes: [filme('1', 'Sing 2', ano: 2021), filme('2', 'Só na antiga')],
      series: [serie('5', 'Minha Série', ano: 2020)],
    );
    // Os mesmos ids com outros itens, como em outro provedor.
    final nova = Catalogo(
      canais: [canal('10', 'Outro canal'), canal('77', 'Canal Um FHD')],
      filmes: [filme('1', 'Outro filme'), filme('2', 'Mais outro'), filme('90', 'Sing 2 (2021)')],
      series: [serie('5', 'Outra série'), serie('60', 'Minha Série (2020)')],
    );

    Future<void> usar() async {
      await r.substituirCatalogo(l, antiga);
      for (final (t, id) in [('canal', '10'), ('filme', '1'), ('filme', '2'), ('serie', '5')]) {
        await r.alternarFavorito(l, t, id);
      }
      await r.registrarCanalRecente(l, '10');
      await r.salvarProgresso(listaId: l, chave: 'filme:1', tipo: 'filme', titulo: 'Sing 2', posicao: const Duration(minutes: 30), duracao: const Duration(minutes: 100));
      await r.salvarProgresso(
        listaId: l, chave: 'ep:500', tipo: 'episodio', titulo: 'Minha Série',
        posicao: const Duration(minutes: 5), duracao: const Duration(minutes: 40),
        extra: {'serieId': '5', 'serieNome': 'Minha Série', 'temporada': 1, 'numero': 3},
      );
      await r.salvarAmostras(l, 'serie:5', 'abertura', [1, 2]);
      await r.salvarAmostras(l, 'filmes', 'creditos', [9]);
    }

    Future<void> conferirNova() async {
      expect(await r.favoritos(l, 'filme'), ['90']);
      expect(await r.favoritos(l, 'serie'), ['60']);
      expect(await r.favoritos(l, 'canal'), ['77']);
      expect(await r.canaisRecentes(l), ['77']);
      final f = (await r.progresso(l, 'filme:90'))!;
      expect((f.posicaoMs, f.capa), (30 * 60000, 'capa-90'));
      expect(await r.progresso(l, 'filme:1'), isNull);
      expect(await r.amostras(l, 'serie:60', 'abertura'), [1, 2]);
      expect(await r.amostras(l, 'filmes', 'creditos'), [9]);
      expect((await r.continuarAssistindo(l)).map((p) => p.tipo).toSet(), {'filme', 'episodio'});
      // Xtream: o id do episódio aparece ao ler a série.
      await r.religarEpisodios(l, '60', [ep('801', '60', 1, 1), ep('803', '60', 1, 3), ep('903', '60', 2, 3)]);
      final e = (await r.progresso(l, 'ep:803'))!;
      expect(e.posicaoMs, 5 * 60000);
      expect((await r.continuarAssistindo(l)).where((p) => p.tipo == 'episodio').single.chave, 'ep:803');
    }

    test('outro servidor: acha pelo nome e não mostra o item errado', () async {
      await usar();
      await r.substituirCatalogo(l, nova, fonteMudou: true);
      await conferirNova();
    });

    test('lista removida e outra adicionada depois: tudo volta', () async {
      await usar();
      await r.arquivarPessoais(l);
      await r.apagarCatalogo(l);
      expect(await r.favoritos(l, 'filme'), isEmpty);
      expect(await r.continuarAssistindo(l), isEmpty);
      await r.substituirCatalogo(l, nova);
      await conferirNova();
    });

    test('o que não existe na nova fica guardado e volta com a lista antiga', () async {
      await usar();
      await r.substituirCatalogo(l, nova, fonteMudou: true);
      await r.substituirCatalogo(l, antiga, fonteMudou: true);
      expect((await r.favoritos(l, 'filme')).toSet(), {'1', '2'});
      expect(await r.favoritos(l, 'serie'), ['5']);
      expect((await r.progresso(l, 'filme:1'))!.posicaoMs, 30 * 60000);
    });

    test('atualização comum da mesma lista não mexe em nada', () async {
      await usar();
      await r.substituirCatalogo(l, antiga);
      expect((await r.favoritos(l, 'filme')).toSet(), {'1', '2'});
      expect((await r.progresso(l, 'ep:500')), isNotNull);
      expect(await db.select(db.referenciasItens).get(), isEmpty);
    });

    test('lista M3U: o episódio é achado na hora', () async {
      await usar();
      await r.substituirCatalogo(
        l, Catalogo(series: [serie('s', 'Minha Série')], episodios: [ep('e1', 's', 1, 1), ep('e3', 's', 1, 3)]), fonteMudou: true);
      expect((await r.progresso(l, 'ep:e3'))!.posicaoMs, 5 * 60000);
    });

    test('guardar na conta (outro id) leva tudo; apagar a lista leva até o guardado', () async {
      await usar();
      await r.moverLista(l, 'admin-novo');
      expect((await r.favoritos('admin-novo', 'filme')).toSet(), {'1', '2'});
      expect((await r.filme('admin-novo', '1'))!.nome, 'Sing 2');
      expect((await r.sync('admin-novo'))!.ultimaAtualizacao, isNotNull);
      expect(await r.sync(l), isNull);
      await r.arquivarPessoais('admin-novo');
      await r.apagarLista('admin-novo');
      for (final n in await Future.wait([
        db.select(db.favoritos).get(), db.select(db.progressos).get(), db.select(db.referenciasItens).get(), db.select(db.marcacoes).get(),
      ])) {
        expect(n, isEmpty);
      }
    });

    test('banco da 1.0.10 (versão 2) ganha a tabela nova sem perder dados', () async {
      final banco = NativeDatabase.memory(setup: (raw) {
        raw.execute('CREATE TABLE favoritos (lista_id TEXT NOT NULL, tipo TEXT NOT NULL, ext_id TEXT NOT NULL, adicionado_em INTEGER NOT NULL, PRIMARY KEY (lista_id, tipo, ext_id))');
        raw.execute("INSERT INTO favoritos VALUES ('admin-abc','filme','1',1)");
        raw.execute('PRAGMA user_version = 2');
      });
      final velho = AppDatabase(banco);
      expect(await CatalogoRepository(velho).favoritos(l, 'filme'), ['1']);
      expect(await velho.select(velho.referenciasItens).get(), isEmpty);
      await velho.close();
    });
  });
}
