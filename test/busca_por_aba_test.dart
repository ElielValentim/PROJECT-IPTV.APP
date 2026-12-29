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
import 'package:vnexus_tv/data/busca/motor_busca.dart';
import 'package:vnexus_tv/data/iptv/modelos.dart';
import 'package:vnexus_tv/data/local/catalogo_repository.dart';
import 'package:vnexus_tv/data/local/database.dart';
import 'package:vnexus_tv/data/local/listas_store.dart';
import 'package:vnexus_tv/data/local/preferences.dart';
import 'package:vnexus_tv/features/ao_vivo/ao_vivo_screen.dart';
import 'package:vnexus_tv/features/busca/busca_screen.dart';
import 'package:vnexus_tv/features/busca/escopo_busca.dart';
import 'package:vnexus_tv/features/busca/voz_busca.dart';
import 'package:vnexus_tv/features/filmes/vod_screen.dart';
import 'package:vnexus_tv/features/listas/listas_controller.dart';
import 'package:vnexus_tv/features/shell/app_shell.dart';
import 'package:vnexus_tv/router/rotas.dart';

import 'golden/golden_utils.dart';

/// APP-18: lupa das abas e sugestões nas telas de verdade (banco em memória,
/// isolate da busca ligado, itens fictícios).
class _Listas extends ListasController {
  @override
  EstadoListas build() => const EstadoListas(
    carregado: true,
    contaLida: true,
    ativaId: 'L',
    listas: [ListaConfig(id: 'L', nome: 'Teste', tipo: TipoLista.m3u, origem: OrigemLista.admin)],
  );
}

class _Voz implements MotorVoz {
  @override
  Future<bool> disponivel() async => defaultTargetPlatform == TargetPlatform.android;
  @override
  Future<bool> ouvir({required void Function(String, bool) onTexto, required VoidCallback onParou}) async {
    onTexto('homen aranha', true);
    return true;
  }

  @override
  Future<void> parar() async {}
}

enum Aparelho { celular, tv, windows }

void main() {
  late AppDatabase db;
  late MotorBusca motor;
  late GoRouter rotas;

  Future<void> pausa(WidgetTester t, [int vezes = 8]) async {
    for (var i = 0; i < vezes; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tecla(WidgetTester t, LogicalKeyboardKey k, [int n = 1]) async {
    for (var i = 0; i < n; i++) {
      await t.sendKeyEvent(k);
      await t.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> abrir(WidgetTester t, Aparelho a, String rota) async {
    final tv = a != Aparelho.celular;
    await prepararTela(t, tv: tv);
    SharedPreferences.setMockInitialValues({'cfg.previaAutomatica': false});
    final prefs = await SharedPreferences.getInstance();
    db = AppDatabase(NativeDatabase.memory());
    motor = MotorBusca();
    const nomes = ['Homem-Aranha', 'Homem Aranha 2', 'Homem de Ferro', 'Rocky 3'];
    await CatalogoRepository(db).substituirCatalogo('L', Catalogo(
      categorias: const [
        CategoriaItem(tipo: TipoConteudo.filme, id: 'cf', nome: 'Ação'),
        CategoriaItem(tipo: TipoConteudo.serie, id: 'cs', nome: 'Drama'),
        CategoriaItem(tipo: TipoConteudo.aoVivo, id: 'ca', nome: 'Abertos'),
      ],
      canais: [for (final (i, n) in ['Canal $_x', ...nomes].indexed) CanalItem(id: 'c$i', nome: n, categoriaId: 'ca', numero: i + 1, ordem: i)],
      filmes: [for (final (i, n) in [...nomes, for (var k = 0; k < 40; k++) 'Filme $k'].indexed) FilmeItem(id: 'f$i', nome: n, categoriaId: 'cf', ordem: i)],
      series: [for (final (i, n) in nomes.indexed) SerieItem(id: 's$i', nome: n, categoriaId: 'cs', ordem: i)],
    ));
    rotas = GoRouter(initialLocation: rota, routes: [
      ShellRoute(
        builder: (_, s, child) => AppShell(local: s.uri.path, child: child),
        routes: [
          GoRoute(path: Rotas.inicio, pageBuilder: (_, _) => const NoTransitionPage(child: Text('tela início'))),
          GoRoute(path: Rotas.filmes, pageBuilder: (_, _) => const NoTransitionPage(child: VodScreen(key: ValueKey('f'), tipo: TipoConteudo.filme))),
          GoRoute(path: Rotas.series, pageBuilder: (_, _) => const NoTransitionPage(child: VodScreen(key: ValueKey('s'), tipo: TipoConteudo.serie))),
          GoRoute(path: Rotas.aoVivo, pageBuilder: (_, _) => const NoTransitionPage(child: AoVivoScreen())),
          GoRoute(path: Rotas.busca, pageBuilder: (_, s) {
            final e = EscopoBusca.de(s.uri.queryParameters['escopo']);
            return NoTransitionPage(child: BuscaScreen(key: ValueKey(e), escopo: e));
          }),
        ],
      ),
    ]);
    await t.pumpWidget(ProviderScope(
      overrides: [
        isTvProvider.overrideWithValue(tv),
        sharedPrefsProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(db),
        motorBuscaProvider.overrideWithValue(motor),
        motorVozProvider.overrideWithValue(_Voz()),
        listasProvider.overrideWith(_Listas.new),
        sincronizacaoAutomaticaProvider.overrideWithValue(null),
      ],
      child: MaterialApp.router(
        theme: construirTema(CorDestaque.magenta.cor),
        scrollBehavior: const VnRolagem(),
        routerConfig: rotas,
        builder: (_, c) => VnModo(tv: tv, child: VoltarDesktop(child: GarantirFocoTv(ativo: tv, mudancas: rotas.routerDelegate, child: c!))),
      ),
    ));
    await pausa(t);
  }

  void testar(String nome, Aparelho a, String rota, Future<void> Function(WidgetTester t) corpo) => testWidgets(nome, (t) async {
    debugDefaultTargetPlatformOverride = a == Aparelho.windows ? TargetPlatform.windows : TargetPlatform.android;
    try {
      await abrir(t, a, rota);
      await corpo(t);
      expect(t.takeException(), isNull);
    } finally {
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
      motor.fechar();
      await t.runAsync(db.close);
      debugDefaultTargetPlatformOverride = null;
    }
  });

  String? rotulo() => FocusManager.instance.primaryFocus?.debugLabel;
  T? focado<T extends Widget>() => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<T>();
  final lupa = find.descendant(of: find.byType(VnHeader), matching: find.byIcon(Icons.search_rounded));
  final naBusca = find.byType(BuscaView);
  Finder bloco(String s) => find.textContaining(RegExp('^$s · '));

  void soTipo(EscopoBusca e) {
    expect(bloco('CANAIS'), e.incluiCanais ? findsOneWidget : findsNothing);
    expect(bloco('FILMES'), e.incluiFilmes ? findsOneWidget : findsNothing);
    expect(bloco('SÉRIES'), e.incluiSeries ? findsOneWidget : findsNothing);
  }

  const abas = [(Rotas.filmes, EscopoBusca.filmes, 'Filmes'), (Rotas.series, EscopoBusca.series, 'Séries'), (Rotas.aoVivo, EscopoBusca.canais, 'Ao vivo')];

  for (final (rota, escopo, nome) in abas) {
    testar('TV, $nome: a lupa é alcançada pelas setas, busca só na aba e o Voltar retorna', Aparelho.tv, rota, (t) async {
      expect(lupa, findsOneWidget);
      expect(rotulo(), isNot(rotuloLupa), reason: 'a tela não começa pela lupa');
      expect(FocusManager.instance.primaryFocus, isNot(isA<FocusScopeNode>()));
      for (var i = 0; i < 6 && rotulo() != rotuloLupa; i++) {
        await tecla(t, LogicalKeyboardKey.arrowUp);
      }
      expect(rotulo(), rotuloLupa);
      expect(t.widget<VnAnelFoco>(find.ancestor(of: lupa, matching: find.byType(VnAnelFoco)).first).ativo, isTrue);
      await tecla(t, LogicalKeyboardKey.select);
      await pausa(t);
      expect(naBusca, findsOneWidget);
      expect(find.text(escopo.dica), findsOneWidget);
      expect(find.widgetWithText(VnFoco, 'A'), findsOneWidget);
      expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);
      // Teclado da tela: digita "HO" e o foco continua nele.
      for (final l in ['H', 'O', 'M']) {
        await t.tap(find.widgetWithText(VnFoco, l).first);
        await pausa(t, 2);
      }
      await pausa(t);
      expect(find.text('SUGESTÕES'), findsOneWidget);
      soTipo(escopo);
      expect(focado<VnFoco>(), isNotNull);
      expect(find.descendant(of: find.byType(ListView), matching: find.byWidget(focado<VnFoco>()!)), findsNothing, reason: 'sugestão não rouba o foco');
      await t.binding.handlePopRoute();
      await pausa(t);
      expect(naBusca, findsNothing);
      expect(rotulo(), rotuloLupa, reason: 'volta à mesma aba, na mesma posição');
      await tecla(t, LogicalKeyboardKey.arrowDown);
      expect(rotulo(), isNot(rotuloLupa));
    });

    testar('Windows, $nome: clique e Enter na lupa abrem com o campo em foco; Esc e Backspace voltam', Aparelho.windows, rota, (t) async {
      await t.tap(lupa, kind: PointerDeviceKind.mouse);
      await pausa(t);
      expect((naBusca.evaluate().length, rotulo()), (1, rotuloCampoBusca));
      expect(find.text(escopo.dica), findsOneWidget);
      expect(find.widgetWithText(VnFoco, 'A'), findsNothing);
      t.testTextInput.enterText('homen aranha');
      await pausa(t);
      soTipo(escopo);
      expect(find.textContaining('Você quis dizer: Homem-Aranha', findRichText: true), findsOneWidget);
      await tecla(t, LogicalKeyboardKey.escape);
      await pausa(t);
      expect((naBusca.evaluate().length, rotulo()), (0, rotuloLupa));
      await tecla(t, LogicalKeyboardKey.enter);
      await pausa(t);
      expect(rotulo(), rotuloCampoBusca);
      await tecla(t, LogicalKeyboardKey.backspace);
      await pausa(t);
      expect(naBusca, findsNothing);
      expect(lupa, findsOneWidget);
    });

    testar('celular, $nome: lupa como antes, busca só na aba', Aparelho.celular, rota, (t) async {
      await t.tap(lupa);
      await pausa(t);
      await t.enterText(find.byType(TextField), 'pomem aranha');
      await pausa(t);
      soTipo(escopo);
      expect(find.textContaining('Você quis dizer: Homem-Aranha', findRichText: true), findsOneWidget);
      await t.binding.handlePopRoute();
      await pausa(t, 3);
      expect(find.text('tela início'), findsOneWidget);
    });
  }

  for (final a in [Aparelho.tv, Aparelho.windows]) {
    testar('${a.name}, Ao vivo: a direita do primeiro canal vai aos botões, não à lupa', a, Rotas.aoVivo, (t) async {
      await pausa(t);
      expect(focado<VnLinhaCanal>(), isNotNull, reason: 'começa no canal');
      await tecla(t, LogicalKeyboardKey.arrowRight);
      expect(rotulo(), isNot(rotuloLupa));
      expect(find.descendant(of: find.byWidget(focado<VnFoco>()!), matching: find.text('Tela cheia')), findsOneWidget);
    });
  }

  for (final a in [Aparelho.tv, Aparelho.windows]) {
    testar('${a.name}, Ao vivo: esquerda e cima ficam no canal, sem voltar a "Tela cheia"', a, Rotas.aoVivo, (t) async {
      await pausa(t);
      final primeiro = focado<VnLinhaCanal>()!.nome;
      await tecla(t, LogicalKeyboardKey.arrowRight);
      expect(focado<VnLinhaCanal>(), isNull);
      await tecla(t, LogicalKeyboardKey.arrowLeft);
      await pausa(t);
      expect(focado<VnLinhaCanal>(), isNotNull, reason: 'uma seta basta');
      // Sobe até o primeiro canal: ele também segura o foco.
      for (var i = 0; i < 12 && focado<VnLinhaCanal>()?.nome != primeiro; i++) {
        await tecla(t, LogicalKeyboardKey.arrowUp);
        expect(focado<VnLinhaCanal>(), isNotNull, reason: 'subida $i');
      }
      await pausa(t);
      expect(focado<VnLinhaCanal>()?.nome, primeiro);
    });
  }

  testar('TV: escolher sugestão preenche, mostra os resultados e leva o foco ao primeiro', Aparelho.tv, Rotas.busca, (t) async {
    for (final l in ['H', 'O', 'M']) {
      await t.tap(find.widgetWithText(VnFoco, l).first);
      await pausa(t, 2);
    }
    await pausa(t);
    soTipo(EscopoBusca.geral);
    expect(find.text('Homem-Aranha'), findsWidgets);
    for (var i = 0; i < 8 && focado<ListView>() == null; i++) {
      await tecla(t, LogicalKeyboardKey.arrowRight);
    }
    expect(focado<ListView>(), isNotNull, reason: 'as setas chegam às sugestões');
    for (var i = 0; i < 8 && rotulo() != null && focado<VnLinhaCanal>() != null; i++) {
      await tecla(t, LogicalKeyboardKey.arrowUp);
    }
    await tecla(t, LogicalKeyboardKey.select);
    await pausa(t);
    expect(find.text('SUGESTÕES'), findsNothing);
    expect(focado<VnLinhaCanal>() ?? focado<VnPosterCard>(), isNotNull);
  });

  testar('TV: a voz usa a mesma busca tolerante', Aparelho.tv, Rotas.busca, (t) async {
    await t.tap(find.byIcon(Icons.mic_none_rounded));
    await pausa(t);
    expect(find.textContaining('Você quis dizer: Homem-Aranha', findRichText: true), findsOneWidget);
    soTipo(EscopoBusca.geral);
  });

  testar('Windows: sugestão por setas e Enter, e por clique, volta para o campo', Aparelho.windows, Rotas.busca, (t) async {
    t.testTextInput.enterText('homem ar');
    await pausa(t);
    await tecla(t, LogicalKeyboardKey.arrowRight);
    expect(focado<ListView>(), isNotNull);
    await tecla(t, LogicalKeyboardKey.enter);
    await pausa(t);
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, startsWith('Homem'));
    expect(rotulo(), rotuloCampoBusca);
    t.testTextInput.enterText('rock');
    await pausa(t);
    await t.tap(find.descendant(of: find.byType(Wrap), matching: find.text('Rocky 3')), kind: PointerDeviceKind.mouse);
    await pausa(t);
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, 'Rocky 3');
    expect(rotulo(), rotuloCampoBusca);
  });

  testar('nada encontrado: mensagem clara, com a aba', Aparelho.windows, '/busca?escopo=filmes', (t) async {
    t.testTextInput.enterText('zzzzqqq');
    await pausa(t);
    expect(find.text('Nada encontrado para "zzzzqqq" em Filmes.'), findsOneWidget);
    t.testTextInput.enterText('');
    await pausa(t);
    expect(find.textContaining('Nada encontrado'), findsNothing);
  });

  testar('banco com problema: avisa em vez de ficar girando', Aparelho.windows, Rotas.busca, (t) async {
    await t.runAsync(() => db.customStatement('DROP TABLE filmes'));
    motor.fechar();
    t.testTextInput.enterText('homem');
    await pausa(t);
    expect(find.text('Não foi possível buscar agora.'), findsOneWidget);
  });

  testWidgets('conteúdo que demora: o foco espera por ele em vez de ficar na lupa', (t) async {
    await prepararTela(t, tv: true);
    final pronto = ValueNotifier(false);
    await t.pumpWidget(MaterialApp(
      theme: construirTema(CorDestaque.magenta.cor),
      builder: (_, c) => GarantirFocoTv(ativo: true, mudancas: ChangeNotifier(), child: c!),
      home: VnModo(tv: true, child: Scaffold(body: Column(children: [
        VnHeader(titulo: 'Filmes', tv: true, onBuscar: () {}),
        ValueListenableBuilder(valueListenable: pronto, builder: (_, p, _) => p ? VnBotao(texto: 'Item', onTap: () {}) : const SizedBox()),
      ]))),
    ));
    await t.pump(const Duration(seconds: 2));
    expect(rotulo(), isNot(rotuloLupa));
    pronto.value = true;
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.pump();
    expect(focado<VnBotao>(), isNotNull);
    await t.pumpWidget(const SizedBox());
  });

  for (final tv in [false, true]) {
    for (final escala in [1.0, 1.2]) {
      testWidgets('legenda dos pôsteres inteira com letra ${escala}x (${tv ? 'TV' : 'celular'})', (t) async {
        await prepararTela(t, tv: tv);
        await t.pumpWidget(MaterialApp(
          theme: construirTema(CorDestaque.magenta.cor),
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: escala,
            maxScaleFactor: escala,
            child: VnModo(tv: tv, child: Scaffold(body: BuscaView(
              tv: tv,
              controller: TextEditingController(text: 'gata'),
              resultado: (canais: const [], filmes: [_filme], series: const []),
            ))),
          ),
        ));
        await t.pump(const Duration(milliseconds: 300));
        expect(t.takeException(), isNull);
        expect(find.text('Página à Gata'), findsWidgets);
      });
    }
  }
}

const _x = 'Um';
const _filme = FilmeRow(id: 1, listaId: 'L', extId: 'f', nome: 'Página à Gata', nomeNorm: '', categoriaId: 'c', ordem: 0);
