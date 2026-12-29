import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/data/busca/indice_busca.dart';
import 'package:vnexus_tv/data/busca/motor_busca.dart';
import 'package:vnexus_tv/data/iptv/modelos.dart';
import 'package:vnexus_tv/data/local/catalogo_repository.dart';
import 'package:vnexus_tv/data/local/database.dart';

/// APP-18: regras da busca, com nomes fictícios ou genéricos (nenhuma lista real).
IndiceBusca indice({List<String> canais = const [], List<String> filmes = const [], List<String> series = const [], String Function(String)? categoria}) {
  final i = IndiceBusca();
  for (final (t, l) in [(0, canais), (1, filmes), (2, series)]) {
    i.acrescentar(t, [for (final (k, n) in l.indexed) [k, n, categoria?.call(n) ?? 'c', n].join(separadorCampo)].join(separadorItem));
  }
  return i..fechar();
}

const todos = {0, 1, 2};

Future<List<String>> achar(IndiceBusca i, String q, {int tipo = 1, Set<int>? tipos}) async =>
    (await i.consultar(ConsultaBusca(q, tipos: tipos ?? todos)))!.ids[tipo] ?? const [];

void main() {
  const escritas = ['homem aranha', 'homem-aranha', 'homemaranha', 'homem aranpa', 'pomem aranha', 'homen aranha', 'hoemm aranha', 'homem ara'];
  const comESem = ['Homem-Aranha', 'Homem Aranha 2', 'O Fantástico HOMEM-ARANHA (2012) [4K]'];
  const outros = ['Homem de Ferro', 'Aranhas em Fuga', 'Mulher-Gato', 'Rocky 3', 'Guarani'];

  for (final (aba, tipos) in const [('geral', todos), ('Filmes', {1}), ('Séries', {2}), ('Ao vivo', {0})]) {
    for (final q in escritas) {
      test('$aba: "$q" acha Homem-Aranha com e sem hífen, e só nos tipos da aba', () async {
        final nomes = [...outros, ...comESem];
        final i = indice(canais: nomes, filmes: nomes, series: nomes);
        final r = (await i.consultar(ConsultaBusca(q, tipos: tipos)))!;
        expect(r.ids.keys.toSet(), tipos);
        for (final t in tipos) {
          expect(r.ids[t]!.toSet(), comESem.toSet(), reason: 'tipo $t');
        }
      });
    }
  }

  test('maiúsculas, acentos, cedilha, pontuação, espaços e acento decomposto', () async {
    final i = indice(filmes: ['Ação & Reação', 'CORAÇÃO  de Aço!', 'Sa\u0303o Joa\u0303o', "D'Água"]);
    expect(await achar(i, 'acao reacao'), ['Ação & Reação']);
    expect(await achar(i, '  Coracao   DE aco '), ['CORAÇÃO  de Aço!']);
    expect(await achar(i, 'são joão'), ['Sa\u0303o Joa\u0303o']);
    expect(await achar(i, 'dagua'), ["D'Água"]);
  });

  test('erros por tamanho da palavra: 4 nenhum, 5 a 8 um, 9 ou mais dois', () async {
    final i = indice(filmes: ['Lobo', 'Matrix', 'Transformers']);
    expect(await achar(i, 'loba'), isEmpty);
    expect(await achar(i, 'matrux'), ['Matrix']); // trocada
    expect(await achar(i, 'marix'), ['Matrix']); // faltando
    expect(await achar(i, 'mattrix'), ['Matrix']); // sobrando
    expect(await achar(i, 'amtrix'), ['Matrix']); // invertida, na primeira letra
    expect(await achar(i, 'natrux'), isEmpty);
    expect(await achar(i, 'tramsforners'), ['Transformers']);
    expect(await achar(i, 'tramsfornerz'), isEmpty);
  });

  test('números batem exatamente', () async {
    final i = indice(filmes: ['Rocky 2', 'Rocky 3', 'Rocky 20', 'Rocky', '1917', '2012']);
    expect(await achar(i, 'rocky 2'), ['Rocky 2']);
    expect(await achar(i, 'rocky2'), ['Rocky 2']);
    expect(await achar(i, 'rokcy 3'), ['Rocky 3']);
    expect(await achar(i, 'rocky 4'), isEmpty);
    expect(await achar(i, '2013'), isEmpty);
    expect((await achar(i, 'rocky')).length, 4);
  });

  test('nomes curtos não trazem canais errados', () async {
    final i = indice(canais: ['ESPN', 'ESPN 2 HD', 'ESPN2', 'SBT', 'SBT Interior', 'S Bteam', 'Esporte', 'STB News', 'Jobs Betting', 'EPSN Teste', 'Espanha TV']);
    expect(await achar(i, 'espn', tipo: 0), ['ESPN', 'ESPN 2 HD', 'ESPN2']);
    expect(await achar(i, 'sbt', tipo: 0), ['SBT', 'SBT Interior']);
    expect(await achar(i, 'espn 2', tipo: 0), ['ESPN2', 'ESPN 2 HD']);
  });

  test('ordem: igual, começa com, contém todas as palavras, parecido', () async {
    final i = indice(filmes: ['Terro', 'A Terra Prometida', 'Superterra', 'Terra Nova', 'Terra']);
    expect(await achar(i, 'terra'), ['Terra', 'Terra Nova', 'A Terra Prometida', 'Superterra', 'Terro']);
  });

  test('sugestões: até 6, sem repetir, nome original; e "você quis dizer" só sem resultado exato', () async {
    final i = indice(
      canais: ['Homem TV'],
      filmes: ['Homem-Aranha', 'Homem Aranha', 'Homem-Aranha [4K]', 'Homem-Aranha FHD', for (var k = 1; k < 10; k++) 'Homem-Aranha $k'],
    );
    final r = (await i.consultar(const ConsultaBusca('homem ara', tipos: todos)))!;
    expect(r.sugestoes, hasLength(6));
    expect(r.sugestoes.first, 'Homem-Aranha');
    expect(r.sugestoes.toSet(), hasLength(6));
    expect(r.sugestoes, isNot(contains('Homem Aranha')));
    expect(r.quisDizer, isNull);
    final p = (await i.consultar(const ConsultaBusca('pomem aranpa', tipos: todos)))!;
    expect(p.quisDizer, 'Homem-Aranha');
    expect(p.exatos, isEmpty);
    expect(p.ids[1], isNotEmpty);
    expect((await i.consultar(const ConsultaBusca('homem', tipos: {0})))!.sugestoes, ['Homem TV']);
  });

  test('categoria bloqueada não aparece nem como sugestão', () async {
    final i = indice(filmes: ['Homem-Aranha', 'Homem Oculto'], categoria: (n) => n.contains('Oculto') ? 'x' : 'c');
    final r = (await i.consultar(const ConsultaBusca('homem', tipos: todos, ocultas: {1: {'x'}})))!;
    expect(r.ids[1], ['Homem-Aranha']);
    expect(r.sugestoes, ['Homem-Aranha']);
    final e = (await i.consultar(const ConsultaBusca('homem ocultu', tipos: todos, ocultas: {1: {'x'}})))!;
    expect(e.ids, isEmpty);
    expect(e.quisDizer, isNull);
  });

  test('junta com erro ("homemaranpa") e nome junto na lista', () async {
    final i = indice(filmes: ['Homem-Aranha', 'Homemaranha', 'Mulher-Gato']);
    expect((await achar(i, 'homemaranpa')).toSet(), {'Homem-Aranha', 'Homemaranha'});
    expect((await achar(i, 'homem aranha')).toSet(), {'Homem-Aranha', 'Homemaranha'});
  });

  test('só símbolos: nada, sem erro', () async {
    expect((await indice(filmes: ['Terra']).consultar(const ConsultaBusca('--- !!', tipos: todos)))!.ids, isEmpty);
  });

  group('isolate e banco', () {
    late AppDatabase db;
    late CatalogoRepository repo;
    late MotorBusca motor;
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = CatalogoRepository(db);
      motor = MotorBusca();
    });
    tearDown(() async {
      motor.fechar();
      await db.close();
    });

    Catalogo catalogo(int n) {
      const a = ['Sombra', 'Fronteira', 'Estrela', 'Caminho', 'Segredo', 'Noite', 'Cidade', 'Reino', 'Viagem', 'Tempestade', 'Silêncio', 'Coração'];
      const b = ['Perdida', 'Dourado', 'Infinita', 'Selvagem', 'Vermelha', 'Distante', 'Proibido', 'Eterna', 'Gelada', 'Esquecido', 'Invisível'];
      String nome(int i) => '${a[i % a.length]} ${b[i % b.length]} ${String.fromCharCodes([for (var k = i, z = 0; z < 6; z++, k = k ~/ 7 + i % 13) 97 + (k * 7 + z) % 26])} ${i % 90}';
      return Catalogo(
        categorias: const [CategoriaItem(id: 'c', nome: 'Geral', tipo: TipoConteudo.filme)],
        canais: [for (var i = 0; i < n ~/ 10; i++) CanalItem(id: 'c$i', nome: 'Canal ${nome(i)}', categoriaId: 'c', ordem: i)],
        filmes: [
          for (var i = 0; i < n * 7 ~/ 10; i++) FilmeItem(id: 'f$i', nome: nome(i), categoriaId: 'c', ordem: i),
          const FilmeItem(id: 'alvo', nome: 'Homem-Aranha', categoriaId: 'c', ordem: 999999),
        ],
        series: [for (var i = 0; i < n * 2 ~/ 10; i++) SerieItem(id: 's$i', nome: nome(i * 3), categoriaId: 'c', ordem: i)],
      );
    }

    test('lê em partes, prepara uma vez, não mistura listas e descarta a busca antiga', () async {
      await repo.substituirCatalogo('outra', const Catalogo(filmes: [FilmeItem(id: 'x', nome: 'Homem-Aranha', categoriaId: 'c')]));
      await repo.substituirCatalogo('L', catalogo(2000));
      var leituras = 0;
      Future<void> preparar(String k) => motor.preparar(k, () {
        leituras++;
        return repo.nomesParaBusca('L', porParte: 300);
      });
      await Future.wait([preparar('L|1'), preparar('L|1')]);
      await preparar('L|1');
      expect(leituras, 1);
      final antiga = motor.buscar(const ConsultaBusca('sombra', tipos: todos));
      final nova = motor.buscar(const ConsultaBusca('homen aranha', tipos: todos));
      expect(await antiga, isNull);
      expect((await nova)!.ids, {1: ['alvo']});
      await preparar('L|2');
      expect(leituras, 2);
    });

    test('isolate que cai avisa e a busca seguinte recomeça', () async {
      await expectLater(motor.preparar('a', () => Stream.error(StateError('banco'))), throwsStateError);
      await repo.substituirCatalogo('L', catalogo(100));
      await motor.preparar('a', () => repo.nomesParaBusca('L'));
      expect((await motor.buscar(const ConsultaBusca('homem ara', tipos: todos)))!.ids[1], ['alvo']);
    });

    test('50 mil itens', () async {
      await repo.substituirCatalogo('L', catalogo(50000));
      final t = Stopwatch()..start();
      await motor.preparar('L', () => repo.nomesParaBusca('L'));
      final linhas = ['preparar (uma vez): ${t.elapsedMilliseconds} ms'];
      for (final q in ['h', 'ho', 'homem ara', 'homem aranha', 'hoemm aranpa', 'homemaranpa', 'sombra', 'sonbra perdidda', 'zzzzqqqq wwwwkkkk']) {
        final ms = <int>[];
        for (var k = 0; k < 3; k++) {
          t.reset();
          await motor.buscar(ConsultaBusca(q, tipos: todos));
          ms.add(t.elapsedMilliseconds);
        }
        ms.sort();
        linhas.add('"$q": mediana ${ms[1]} ms, pior ${ms.last} ms');
        expect(ms[1], lessThan(2000));
      }
      // Filtro ligado (APP-19): tudo da categoria e a busca dentro dela.
      for (final q in ['', 'homem ara']) {
        t.reset();
        final r = await motor.buscar(ConsultaBusca(q, tipos: const {1, 2}, categorias: const {1: {'c'}, 2: {'c'}}));
        linhas.add('filtro com 45 mil, "$q": ${t.elapsedMilliseconds} ms');
        expect(t.elapsedMilliseconds, lessThan(2000));
        if (q.isEmpty) expect(r!.ids[1]!.length + r.ids[2]!.length, 45001);
      }
      // ignore: avoid_print
      print('MEDIDA ${linhas.join('\nMEDIDA ')}');
      expect((await motor.buscar(const ConsultaBusca('hoemm aranpa', tipos: todos)))!.quisDizer, 'Homem-Aranha');
    }, timeout: const Timeout(Duration(minutes: 3)));
  });
}
