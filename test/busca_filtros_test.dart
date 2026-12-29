import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/core/tv/garantir_foco.dart';
import 'package:vnexus_tv/core/tv/voltar_desktop.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/data/busca/filtros_busca.dart';
import 'package:vnexus_tv/data/busca/motor_busca.dart';
import 'package:vnexus_tv/data/iptv/modelos.dart';
import 'package:vnexus_tv/data/local/catalogo_repository.dart';
import 'package:vnexus_tv/data/local/database.dart';
import 'package:vnexus_tv/data/local/listas_store.dart';
import 'package:vnexus_tv/data/local/preferences.dart';
import 'package:vnexus_tv/features/busca/busca_screen.dart';
import 'package:vnexus_tv/features/busca/escopo_busca.dart';
import 'package:vnexus_tv/features/busca/voz_busca.dart';
import 'package:vnexus_tv/features/conteudo/providers.dart';
import 'package:vnexus_tv/features/listas/listas_controller.dart';
import 'package:vnexus_tv/features/shell/app_shell.dart';
import 'package:vnexus_tv/router/rotas.dart';

import 'golden/golden_utils.dart';

/// APP-19: "Buscas populares" como filtro por categoria. Itens fictícios.
class _Listas extends ListasController {
  @override
  EstadoListas build() => const EstadoListas(
    carregado: true,
    contaLida: true,
    ativaId: 'L',
    listas: [ListaConfig(id: 'L', nome: 'Teste', tipo: TipoLista.m3u, origem: OrigemLista.admin)],
  );
}

class _SemVoz implements MotorVoz {
  @override
  Future<bool> disponivel() async => false;
  @override
  Future<bool> ouvir({required void Function(String, bool) onTexto, required VoidCallback onParou}) async => false;
  @override
  Future<void> parar() async {}
}

final _bloqueadas = StateProvider<Set<String>>((_) => const {});

enum Aparelho { celular, tv, windows }

const _categorias = {
  'lan': 'SÉRIES | Lançamentos 2026', 'net': '★ NETFLIX ★', 'net2': 'Netflix 4K', 'hbo': 'HBO Max',
  'ama': 'Prime Video', 'dis': 'Disney+', 'glo': 'Globo Play', 'dra': 'Drama', 'cin': 'Cinemax',
};

/// (id, nome, categoria, ano), para filmes (prefixo F) e séries (prefixo S).
const _titulos = [
  ('lan1', 'Estreia Nova', 'lan', null),
  ('net1', 'Genesis Azul', 'net', 2020),
  ('net1b', 'Genesis Azul', 'net2', 2020), // o mesmo título em outra categoria do filtro
  ('net1c', 'Genesis Azul', 'net2', 1984), // outra obra
  ('net2', 'Vale Perdido', 'net', null),
  ('hbo1', 'Trono de Vidro', 'hbo', null),
  ('ama1', 'Reino Prime', 'ama', null),
  ('dis1', 'Castelo Encantado', 'dis', null),
  ('glo1', 'Novela das Dez', 'glo', null),
  ('dra1', 'Os Dez Mandamentos', 'dra', null),
  ('dra2', 'Netflix Documentada', 'dra', null), // o nome do título não conta
  ('cin1', 'Sessao Noturna', 'cin', null),
];

void main() {
  group('nomes de categoria', () {
    const aceitos = {
      FiltroBusca.lancamentos: ['Lançamento', 'LANÇAMENTOS', 'Filmes | Lancamentos 2026'],
      FiltroBusca.netflix: ['Netflix', 'SÉRIES | NETFLIX', '[N] netflix 4K'],
      FiltroBusca.hboMax: ['HBO', 'HBO Max', 'HBOMAX', 'Max', 'Séries - MAX'],
      FiltroBusca.amazonPrime: ['Prime Video', 'Amazon Prime Video', 'AMAZON PRIME', 'PrimeVideo', 'Amazon'],
      FiltroBusca.disney: ['Disney', 'Disney+', 'Disney Plus', 'DISNEYPLUS'],
      FiltroBusca.globoPlay: ['Globoplay', 'Globo Play', 'GLOBO-PLAY'],
    };
    const nenhum = ['Cinemax', 'Cine Max', 'Maxwell', 'Globo', 'Playlist', 'Prime', 'Amazônia', 'Climax', 'Vídeo Prime', 'Ação', ''];
    test('variações aceitas, cada uma só no seu filtro', () {
      for (final e in aceitos.entries) {
        for (final n in e.value) {
          expect([for (final f in FiltroBusca.values) if (f.aceita(n)) f], [e.key], reason: n);
        }
      }
    });
    test('palavras inteiras: parecidos não entram', () {
      for (final n in nenhum) {
        expect([for (final f in FiltroBusca.values) if (f.aceita(n)) f], isEmpty, reason: n);
      }
    });
    test('filtro sem categoria não existe', () {
      expect(filtrosDasCategorias({1: [('a', 'Drama')], 2: [('b', 'Netflix'), ('c', 'NETFLIX KIDS')]}), {
        FiltroBusca.netflix: {2: {'b', 'c'}},
      });
    });
  });

  late AppDatabase db;
  late MotorBusca motor;
  late GoRouter rotas;
  late ProviderContainer caixa;

  Future<void> pausa(WidgetTester t, [int vezes = 8]) async {
    for (var i = 0; i < vezes; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tecla(WidgetTester t, LogicalKeyboardKey k) async {
    await t.sendKeyEvent(k);
    await t.pump(const Duration(milliseconds: 250));
  }

  Future<void> abrir(WidgetTester t, Aparelho a, EscopoBusca e, {Map<String, String> categorias = _categorias, int extras = 0}) async {
    final tv = a != Aparelho.celular;
    await prepararTela(t, tv: tv);
    SharedPreferences.setMockInitialValues({'cfg.previaAutomatica': false});
    final prefs = await SharedPreferences.getInstance();
    db = AppDatabase(NativeDatabase.memory());
    motor = MotorBusca();
    final titulos = [..._titulos, for (var i = 0; i < extras; i++) ('x$i', 'Extra $i', 'net', null)];
    await CatalogoRepository(db).substituirCatalogo('L', Catalogo(
      categorias: [
        for (final tipo in [TipoConteudo.filme, TipoConteudo.serie])
          for (final c in categorias.entries) CategoriaItem(tipo: tipo, id: c.key, nome: c.value),
        const CategoriaItem(tipo: TipoConteudo.aoVivo, id: 'net', nome: 'Netflix'),
      ],
      canais: const [CanalItem(id: 'c1', nome: 'Netflix Canal', categoriaId: 'net', numero: 1), CanalItem(id: 'c2', nome: 'Genesis TV', categoriaId: 'net', numero: 2)],
      filmes: [for (final (i, x) in titulos.indexed) FilmeItem(id: x.$1, nome: 'F ${x.$2}', categoriaId: x.$3, ano: x.$4, ordem: i)],
      series: [for (final (i, x) in titulos.indexed) SerieItem(id: x.$1, nome: 'S ${x.$2}', categoriaId: x.$3, ano: x.$4, ordem: i)],
    ));
    rotas = GoRouter(initialLocation: Rotas.filmes, routes: [
      ShellRoute(
        builder: (_, s, child) => AppShell(local: s.uri.path, child: child),
        routes: [
          for (final r in [Rotas.inicio, Rotas.filmes])
            GoRoute(path: r, pageBuilder: (_, _) => NoTransitionPage(child: VnBotao(texto: 'aba', autofocus: true, onTap: () {}))),
          GoRoute(path: Rotas.busca, pageBuilder: (_, s) {
            final e = EscopoBusca.de(s.uri.queryParameters['escopo']);
            return NoTransitionPage(child: BuscaScreen(key: ValueKey(e), escopo: e));
          }),
        ],
      ),
    ]);
    caixa = ProviderContainer(overrides: [
      isTvProvider.overrideWithValue(tv),
      sharedPrefsProvider.overrideWithValue(prefs),
      databaseProvider.overrideWithValue(db),
      motorBuscaProvider.overrideWithValue(motor),
      motorVozProvider.overrideWithValue(_SemVoz()),
      listasProvider.overrideWith(_Listas.new),
      sincronizacaoAutomaticaProvider.overrideWithValue(null),
      categoriasOcultasProvider.overrideWith((ref, _) async => ref.watch(_bloqueadas)),
    ]);
    await t.pumpWidget(UncontrolledProviderScope(
      container: caixa,
      child: MaterialApp.router(
        theme: construirTema(CorDestaque.magenta.cor),
        scrollBehavior: const VnRolagem(),
        routerConfig: rotas,
        builder: (_, c) => VnModo(tv: tv, child: VoltarDesktop(child: GarantirFocoTv(ativo: tv, mudancas: rotas.routerDelegate, child: c!))),
      ),
    ));
    await pausa(t, 3);
    rotas.push(e.rota);
    await pausa(t);
  }

  void testar(String nome, Aparelho a, EscopoBusca e, Future<void> Function(WidgetTester t) corpo, {Map<String, String> categorias = _categorias, int extras = 0}) =>
      testWidgets(nome, (t) async {
        debugDefaultTargetPlatformOverride = a == Aparelho.windows ? TargetPlatform.windows : TargetPlatform.android;
        try {
          await abrir(t, a, e, categorias: categorias, extras: extras);
          await corpo(t);
          expect(t.takeException(), isNull);
        } finally {
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 1));
          caixa.dispose();
          motor.fechar();
          await t.runAsync(db.close);
          debugDefaultTargetPlatformOverride = null;
        }
      });

  BuscaView view(WidgetTester t) => t.widget<BuscaView>(find.byType(BuscaView));
  Set<String> filmes(WidgetTester t) => {for (final f in view(t).resultado?.filmes ?? <FilmeRow>[]) f.extId};
  Set<String> series(WidgetTester t) => {for (final s in view(t).resultado?.series ?? <SerieRow>[]) s.extId};
  Finder chip(FiltroBusca f) => find.byKey(ValueKey(f));
  String? rotulo() => FocusManager.instance.primaryFocus?.debugLabel;
  final quis = find.textContaining('Você quis dizer', findRichText: true);

  Future<void> tocar(WidgetTester t, FiltroBusca f) async {
    await t.tap(chip(f));
    await pausa(t);
  }

  Future<void> digitar(WidgetTester t, String s) async {
    await t.enterText(find.byType(TextField), s);
    await pausa(t);
  }

  const doFiltro = {
    FiltroBusca.lancamentos: {'lan1'}, FiltroBusca.netflix: {'net1', 'net1c', 'net2'}, FiltroBusca.hboMax: {'hbo1'},
    FiltroBusca.amazonPrime: {'ama1'}, FiltroBusca.disney: {'dis1'}, FiltroBusca.globoPlay: {'glo1'},
  };

  for (final a in Aparelho.values) {
    for (final e in [EscopoBusca.filmes, EscopoBusca.series, EscopoBusca.geral]) {
      testar('${a.name}, ${e.name}: cada filtro mostra todo o seu conteúdo, e só ele', a, e, (t) async {
        for (final f in FiltroBusca.values) {
          await tocar(t, f);
          expect(quis, findsNothing);
          expect(find.text('SUGESTÕES'), findsNothing);
          expect(view(t).controller.text, isEmpty, reason: 'não escreve no campo');
          expect(find.text(e.dicaFiltro(f.nome)), findsOneWidget);
          expect(filmes(t), e.incluiFilmes ? doFiltro[f] : isEmpty, reason: f.nome);
          expect(series(t), e.incluiSeries ? doFiltro[f] : isEmpty, reason: f.nome);
          expect(view(t).resultado!.canais, isEmpty);
          // Um por vez, em destaque, com o "x".
          expect(view(t).filtro, f);
          expect(find.byIcon(Icons.close_rounded), findsOneWidget);
          expect(find.descendant(of: chip(f), matching: find.byIcon(Icons.close_rounded)), findsOneWidget);
          expect(find.byType(VnPosterCard), findsWidgets);
          expect(t.takeException(), isNull);
        }
        await tocar(t, FiltroBusca.globoPlay); // de novo: desliga
        expect((view(t).filtro, view(t).resultado), (null, null));
        expect(find.byIcon(Icons.close_rounded), findsNothing);
      });
    }
  }

  testar('digitar no filtro procura só nele; desmarcar vale para a aba e mantém o texto', Aparelho.celular, EscopoBusca.series, (t) async {
    await tocar(t, FiltroBusca.netflix);
    await digitar(t, 'trono');
    expect(chip(FiltroBusca.netflix), findsOneWidget);
    expect(find.text('Nada encontrado em Netflix'), findsOneWidget);
    expect(view(t).sugestoes, isEmpty);
    await tocar(t, FiltroBusca.netflix);
    expect(view(t).controller.text, 'trono');
    expect(series(t), {'hbo1'});
    // Apagar o texto mantém o filtro e volta a mostrar tudo.
    await tocar(t, FiltroBusca.netflix);
    await digitar(t, 'vale');
    expect(series(t), {'net2'});
    expect(view(t).sugestoes, ['S Vale Perdido']);
    await digitar(t, '');
    expect(view(t).filtro, FiltroBusca.netflix);
    expect(series(t), doFiltro[FiltroBusca.netflix]);
  });

  for (final (e, botao) in [(EscopoBusca.series, 'Buscar em todas as séries'), (EscopoBusca.filmes, 'Buscar em todos os filmes'), (EscopoBusca.geral, 'Buscar em tudo')]) {
    testar('nada no filtro: "$botao" desliga e mantém o texto', Aparelho.celular, e, (t) async {
      await tocar(t, FiltroBusca.netflix);
      await digitar(t, 'trono');
      await t.tap(find.text(botao));
      await pausa(t);
      expect((view(t).filtro, view(t).controller.text), (null, 'trono'));
      expect({...filmes(t), ...series(t)}, {'hbo1'});
    });
  }

  testar('correção: "zenesis" sugere Genesis sem filtro; no filtro, só se existir nele', Aparelho.celular, EscopoBusca.series, (t) async {
    await digitar(t, 'zenesis');
    expect(find.textContaining('Você quis dizer: S Genesis Azul', findRichText: true), findsOneWidget);
    await tocar(t, FiltroBusca.hboMax);
    expect(quis, findsNothing);
    expect(find.text('Nada encontrado em HBO Max'), findsOneWidget);
    await tocar(t, FiltroBusca.netflix);
    expect(find.textContaining('Você quis dizer: S Genesis Azul', findRichText: true), findsOneWidget);
  });

  testar('busca geral: sem filtro continua com canais; com filtro, sem', Aparelho.celular, EscopoBusca.geral, (t) async {
    await digitar(t, 'genesis');
    expect(view(t).resultado!.canais.single.extId, 'c2');
    await tocar(t, FiltroBusca.netflix);
    expect(view(t).resultado!.canais, isEmpty);
    expect(series(t), {'net1', 'net1c'});
    await tocar(t, FiltroBusca.netflix);
    expect(view(t).resultado!.canais, hasLength(1));
  });

  testar('sem categoria, o botão some; sem nenhum, some a seção', Aparelho.celular, EscopoBusca.filmes, (t) async {
    expect(find.text('BUSCAS POPULARES'), findsNothing);
    expect(chip(FiltroBusca.hboMax), findsNothing);
  }, categorias: const {'dra': 'Drama', 'cin': 'Cinemax'});

  testar('categoria bloqueada: não entra no filtro nem deixa o botão', Aparelho.celular, EscopoBusca.series, (t) async {
    await tocar(t, FiltroBusca.netflix);
    caixa.read(_bloqueadas.notifier).state = {'net2', 'hbo'};
    await pausa(t);
    expect(view(t).filtro, FiltroBusca.netflix);
    expect(series(t), {'net1', 'net2'});
    expect(chip(FiltroBusca.hboMax), findsNothing);
    caixa.read(_bloqueadas.notifier).state = {'net', 'net2'};
    await pausa(t);
    expect((view(t).filtro, chip(FiltroBusca.netflix).evaluate().length), (null, 0));
    expect(chip(FiltroBusca.hboMax), findsOneWidget);
  });

  testar('Ao vivo igual à 1.0.13: a categoria é texto digitado', Aparelho.celular, EscopoBusca.canais, (t) async {
    expect(view(t).filtros, isEmpty);
    expect(find.text('BUSCAS POPULARES'), findsOneWidget);
    await t.tap(find.widgetWithText(VnChip, 'Netflix'));
    await pausa(t);
    expect(view(t).controller.text, 'Netflix');
    expect(view(t).resultado!.canais.single.extId, 'c1');
    await digitar(t, 'zenesis');
    expect(find.textContaining('Você quis dizer: Genesis TV', findRichText: true), findsOneWidget);
  });

  for (final a in Aparelho.values) {
    testar('${a.name}: muitos títulos carregam aos poucos até o fim', a, EscopoBusca.filmes, extras: 300, (t) async {
      await tocar(t, FiltroBusca.netflix);
      expect(find.text('FILMES · 303'), findsOneWidget);
      expect(view(t).resultado!.filmes.length, lessThanOrEqualTo(120));
      expect(find.byType(VnPosterCard).evaluate().length, lessThan(60), reason: 'só o que está perto da tela');
      final rolavel = t.state<ScrollableState>(find.ancestor(of: find.byType(VnPosterCard).first, matching: find.byType(Scrollable)).first);
      for (var i = 0; i < 40 && filmes(t).length < 303; i++) {
        rolavel.position.jumpTo(rolavel.position.maxScrollExtent);
        await pausa(t, 1);
      }
      expect(filmes(t), hasLength(303));
    });
  }

  testar('fileira da busca geral também carrega aos poucos', Aparelho.tv, EscopoBusca.geral, extras: 100, (t) async {
    await tocar(t, FiltroBusca.netflix);
    expect(filmes(t), hasLength(60));
    final fileira = find.ancestor(of: find.byType(VnPosterCard).first, matching: find.byType(Scrollable)).first;
    for (var i = 0; i < 20 && filmes(t).length < 103; i++) {
      final p = t.state<ScrollableState>(fileira).position;
      p.jumpTo(p.maxScrollExtent);
      await pausa(t, 1);
    }
    expect(filmes(t), hasLength(103));
  });

  testar('TV: setas chegam ao botão e aos resultados; Voltar desliga o filtro e depois sai', Aparelho.tv, EscopoBusca.series, extras: 30, (t) async {
    for (var i = 0; i < 9 && !(rotulo() ?? '').startsWith('filtro'); i++) {
      await tecla(t, LogicalKeyboardKey.arrowRight);
    }
    expect(rotulo(), startsWith('filtro'), reason: 'do teclado da tela para os filtros');
    for (var i = 0; i < 6 && rotulo() != 'filtro Netflix'; i++) {
      await tecla(t, rotulo() == 'filtro Lançamentos' ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft);
    }
    expect(rotulo(), 'filtro Netflix');
    expect(t.widget<VnAnelFoco>(find.descendant(of: chip(FiltroBusca.netflix), matching: find.byType(VnAnelFoco))).ativo, isTrue);
    await tecla(t, LogicalKeyboardKey.select);
    await pausa(t);
    expect((view(t).filtro, rotulo()), (FiltroBusca.netflix, 'filtro Netflix'));
    VnPosterCard? poster() => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<VnPosterCard>();
    for (var i = 0; i < 3 && poster() == null; i++) {
      await tecla(t, LogicalKeyboardKey.arrowDown);
    }
    expect(poster(), isNotNull);
    for (var i = 0; i < 4; i++) {
      await tecla(t, LogicalKeyboardKey.arrowDown);
      expect(poster(), isNotNull);
    }
    await t.binding.handlePopRoute();
    await pausa(t);
    expect(find.byType(BuscaView), findsOneWidget);
    expect((view(t).filtro, rotulo()), (null, 'filtro Netflix'));
    await t.binding.handlePopRoute();
    await pausa(t);
    expect(find.byType(BuscaView), findsNothing);
    // Sair limpa o filtro.
    rotas.push(EscopoBusca.series.rota);
    await pausa(t);
    expect(view(t).filtro, isNull);
  });

  testar('TV: "Buscar em todas as séries" leva o foco ao primeiro resultado', Aparelho.tv, EscopoBusca.series, (t) async {
    await tocar(t, FiltroBusca.netflix);
    for (final l in ['T', 'R', 'O']) {
      await t.tap(find.widgetWithText(VnFoco, l).first);
      await pausa(t, 5);
    }
    expect(find.text('Nada encontrado em Netflix'), findsOneWidget);
    await t.tap(find.text('Buscar em todas as séries'));
    await pausa(t);
    expect((view(t).filtro, view(t).controller.text), (null, 'TRO'));
    expect(FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<VnPosterCard>()?.titulo, 'S Trono de Vidro');
  });

  testar('Windows: clique, setas e Enter; Esc desliga o filtro e depois sai', Aparelho.windows, EscopoBusca.series, (t) async {
    await t.tap(chip(FiltroBusca.netflix), kind: PointerDeviceKind.mouse);
    await pausa(t);
    expect((view(t).filtro, rotulo()), (FiltroBusca.netflix, rotuloCampoBusca), reason: 'pronto para digitar');
    t.testTextInput.enterText('vale');
    await pausa(t);
    expect(series(t), {'net2'});
    await tecla(t, LogicalKeyboardKey.arrowRight);
    expect(rotulo(), startsWith('filtro'));
    await tecla(t, LogicalKeyboardKey.escape);
    await pausa(t);
    expect((view(t).filtro, view(t).controller.text, rotulo()), (null, 'vale', rotuloCampoBusca));
    expect(view(t).controller.selection, const TextSelection.collapsed(offset: 4), reason: 'a próxima letra não apaga o texto');
    await tecla(t, LogicalKeyboardKey.arrowRight);
    final f = rotulo()!;
    expect(f, startsWith('filtro'));
    await tecla(t, LogicalKeyboardKey.enter);
    await pausa(t);
    expect('filtro ${view(t).filtro!.nome}', f);
    await tecla(t, LogicalKeyboardKey.escape);
    await pausa(t);
    await tecla(t, LogicalKeyboardKey.escape);
    await pausa(t);
    expect(find.byType(BuscaView), findsNothing);
  });
}
