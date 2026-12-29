import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/core/tv/focus_card.dart';
import 'package:vnexus_tv/core/tv/foco_rail.dart';
import 'package:vnexus_tv/core/tv/tv_text_field.dart';
import 'package:vnexus_tv/core/tv/voltar_desktop.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/data/local/preferences.dart';
import 'package:vnexus_tv/features/busca/busca_screen.dart';
import 'package:vnexus_tv/features/demo/dados_demo.dart';

import 'golden/golden_utils.dart';

/// APP-17: teclado e mouse no Windows; no Android e na TV nada muda.
void main() {
  void testar(String nome, Future<void> Function(WidgetTester t) corpo, {TargetPlatform p = TargetPlatform.windows}) {
    testWidgets(nome, (t) async {
      debugDefaultTargetPlatformOverride = p;
      try {
        await corpo(t);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  Future<void> tecla(WidgetTester t, LogicalKeyboardKey k) async {
    await t.sendKeyEvent(k);
    await t.pump(const Duration(milliseconds: 300));
  }

  late TextEditingController ctrl;
  late List<String> buscas;
  late List<String> abertos;

  /// Busca aberta por cima do Início, com menu lateral, como no app.
  Future<void> abrirBusca(WidgetTester t, {bool teclas = false, bool comResultado = true, bool tv = true, Size tam = tamTv}) async {
    await prepararTela(t, tv: tv);
    if (tv) t.view.physicalSize = tam;
    ctrl = TextEditingController();
    buscas = [];
    abertos = [];
    final rotas = GoRouter(routes: [
      GoRoute(path: '/', builder: (c, _) => Scaffold(body: VnBotao(texto: 'Início aberto', autofocus: true, onTap: () => c.push('/busca')))),
      GoRoute(
        path: '/busca',
        builder: (_, _) {
          final tela = BuscaView(
            tv: tv,
            teclasNaTela: teclas,
            controller: ctrl,
            onMudou: (_) {},
            onBuscar: buscas.add,
            resultado: comResultado
                ? (canais: DadosDemo.canais.take(3).toList(), filmes: DadosDemo.filmes, series: const [])
                : null,
            populares: const ['Futebol', 'Notícias'],
            onCanal: (c) => abertos.add(c.nome),
            onFilme: (f) => abertos.add(f.nome),
          );
          return Scaffold(
            body: tv
                ? FocoRailTv(
                    rail: VnRail(itens: const [VnItemNav('Busca', Icons.search_rounded), VnItemNav('Filmes', Icons.theaters_outlined)], selecionado: 0, onSelecionar: (_) {}),
                    conteudo: FocusTraversalGroup(child: tela),
                  )
                : tela,
          );
        },
      ),
    ]);
    addTearDown(rotas.dispose);
    await t.pumpWidget(MaterialApp.router(
      theme: construirTema(CorDestaque.magenta.cor),
      scrollBehavior: const VnRolagem(),
      routerConfig: rotas,
      builder: (_, c) => VnModo(tv: tv, child: VoltarDesktop(child: c!)),
    ));
    await t.pump(const Duration(milliseconds: 300));
    rotas.push('/busca');
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Buscar'), findsOneWidget);
  }

  bool noCampo() => FocusManager.instance.primaryFocus?.debugLabel == 'campo da busca';
  bool naBusca() => find.text('Buscar').evaluate().isNotEmpty;
  T? focado<T extends Widget>() => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<T>();
  final letraA = find.widgetWithText(VnFoco, 'A');

  group('busca no Windows', () {
    for (final tam in const [Size(960, 540), Size(1280, 720), Size(1920, 1080)]) {
      testar('abre com o foco no campo, sem as teclas da tela ($tam)', (t) async {
        await abrirBusca(t, tam: tam);
        expect(noCampo(), isTrue);
        expect(letraA, findsNothing);
        expect(find.text('LIMPAR'), findsNothing);
        t.testTextInput.enterText('gol'); // digitação do teclado, sem nenhum toque antes
        await t.pump();
        expect(ctrl.text, 'gol');
        expect(t.takeException(), isNull);
      });
    }

    testar('Backspace apaga sem sair; só volta com o campo vazio, e não ao segurar', (t) async {
      await abrirBusca(t);
      t.testTextInput.enterText('ab');
      await t.pump();
      await tecla(t, LogicalKeyboardKey.backspace);
      expect((ctrl.text, naBusca()), ('a', true));
      await t.sendKeyDownEvent(LogicalKeyboardKey.backspace);
      await t.sendKeyRepeatEvent(LogicalKeyboardKey.backspace);
      await t.sendKeyRepeatEvent(LogicalKeyboardKey.backspace);
      await t.sendKeyUpEvent(LogicalKeyboardKey.backspace);
      await t.pump(const Duration(milliseconds: 300));
      expect((ctrl.text, naBusca()), ('', true));
      await tecla(t, LogicalKeyboardKey.backspace);
      expect(naBusca(), isFalse);
      expect(find.text('Início aberto'), findsOneWidget);
    });

    testar('Esc volta uma tela, mesmo com texto', (t) async {
      await abrirBusca(t);
      t.testTextInput.enterText('ab');
      await t.pump();
      await tecla(t, LogicalKeyboardKey.escape);
      expect(naBusca(), isFalse);
    });

    testar('Enter busca na hora e o campo continua com o foco', (t) async {
      await abrirBusca(t);
      t.testTextInput.enterText('gol');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pump();
      expect(buscas, ['gol']);
      expect(noCampo(), isTrue);
    });

    testar('setas: campo → resultados → Enter abre; esquerda volta ao campo e depois ao menu', (t) async {
      await abrirBusca(t);
      await tecla(t, LogicalKeyboardKey.arrowRight);
      expect(focado<VnLinhaCanal>()?.nome, isNotNull);
      final nome = focado<VnLinhaCanal>()!.nome;
      await tecla(t, LogicalKeyboardKey.enter);
      expect(abertos, [nome]);
      await tecla(t, LogicalKeyboardKey.arrowLeft);
      expect(noCampo(), isTrue);
      await tecla(t, LogicalKeyboardKey.arrowLeft);
      expect(focado<VnRail>(), isNotNull);
      await tecla(t, LogicalKeyboardKey.arrowRight);
      expect(noCampo(), isTrue);
      await tecla(t, LogicalKeyboardKey.arrowDown);
      expect(focado<VnLinhaCanal>() ?? focado<VnPosterCard>(), isNotNull);
    });

    testar('dentro do texto, as setas laterais andam no texto', (t) async {
      await abrirBusca(t);
      t.testTextInput.enterText('gol');
      await t.pump();
      await tecla(t, LogicalKeyboardKey.arrowLeft);
      expect((noCampo(), ctrl.selection.baseOffset), (true, 2));
      await tecla(t, LogicalKeyboardKey.arrowRight);
      expect((noCampo(), ctrl.selection.baseOffset), (true, 3));
    });

    testar('Tab anda por tudo e nunca perde o foco', (t) async {
      await abrirBusca(t);
      final vistos = <FocusNode>{};
      for (var i = 0; i < 25; i++) {
        await tecla(t, LogicalKeyboardKey.tab);
        final f = FocusManager.instance.primaryFocus!;
        expect(f, isNot(isA<FocusScopeNode>()));
        vistos.add(f);
      }
      expect(vistos.length, greaterThan(4));
      expect(vistos.any((f) => f.debugLabel == 'campo da busca'), isTrue, reason: 'dá a volta e chega ao campo de novo');
    });

    testar('com a opção ligada: teclas com mouse e setas, e o cursor segue no campo', (t) async {
      await abrirBusca(t, teclas: true);
      expect(noCampo(), isTrue);
      await t.tap(letraA, kind: PointerDeviceKind.mouse);
      await t.pump(const Duration(milliseconds: 300));
      expect((ctrl.text, noCampo()), ('A', true));
      await tecla(t, LogicalKeyboardKey.arrowDown);
      final antes = ctrl.text;
      expect(focado<VnFoco>(), isNotNull);
      await tecla(t, LogicalKeyboardKey.enter);
      expect(ctrl.text.length, antes.length + 1);
      await tecla(t, LogicalKeyboardKey.arrowRight);
      await tecla(t, LogicalKeyboardKey.enter);
      expect(ctrl.text.length, antes.length + 2);
    });

    testar('clique em canal e em pôster; a roda rola os resultados', (t) async {
      await abrirBusca(t, tam: const Size(960, 540));
      await t.tap(find.byType(VnLinhaCanal).first, kind: PointerDeviceKind.mouse);
      await t.pump(const Duration(milliseconds: 300));
      expect(abertos, hasLength(1));
      final lista = find.descendant(of: find.byType(BuscaView), matching: find.byType(ListView)).first;
      final antes = t.getTopLeft(find.byType(VnLinhaCanal).first).dy;
      final mouse = TestPointer(9, PointerDeviceKind.mouse)..hover(t.getCenter(lista));
      await t.sendEventToBinding(mouse.scroll(const Offset(0, 60)));
      await t.pump(const Duration(milliseconds: 300));
      expect(t.getTopLeft(find.byType(VnLinhaCanal).first).dy, lessThan(antes));
      await t.tap(find.byType(VnPosterCard).first, kind: PointerDeviceKind.mouse);
      await t.pump(const Duration(milliseconds: 300));
      expect(abertos, hasLength(2));
    });
  });

  Widget app(Widget filho) => MaterialApp(
    theme: construirTema(CorDestaque.magenta.cor),
    scrollBehavior: const VnRolagem(),
    home: VnModo(tv: true, child: Scaffold(body: filho)),
  );

  List<bool> aneis(WidgetTester t) => [for (final a in t.widgetList<VnAnelFoco>(find.byType(VnAnelFoco))) a.ativo];

  group('mouse', () {
    Widget itens(List<String> toques) => app(Column(children: [
      VnBotao(texto: 'Um', autofocus: true, onTap: () => toques.add('um')),
      VnBotao(texto: 'Dois', onTap: () => toques.add('dois')),
      FocusCard(onTap: () => toques.add('tres'), child: const SizedBox(width: 80, height: 40, child: Text('Três'))),
      const VnFoco(child: Text('Sem ação')),
    ]));

    testar('passar o cursor destaca só o item de baixo dele; clicar aciona e leva o foco', (t) async {
      await prepararTela(t, tv: true);
      final toques = <String>[];
      await t.pumpWidget(itens(toques));
      await t.pump(const Duration(milliseconds: 300));
      expect(aneis(t), [true, false, false, false]);
      final m = await t.createGesture(kind: PointerDeviceKind.mouse);
      await m.addPointer(location: const Offset(900, 600));
      addTearDown(m.removePointer);
      for (final (texto, esperado) in [('Dois', [true, true, false, false]), ('Três', [true, false, true, false]), ('Sem ação', [true, false, false, false])]) {
        await m.moveTo(t.getCenter(find.text(texto)));
        await t.pump(const Duration(milliseconds: 300));
        expect(aneis(t), esperado, reason: texto);
      }
      await t.tap(find.text('Dois'), kind: PointerDeviceKind.mouse);
      await t.pump(const Duration(milliseconds: 300));
      expect(toques, ['dois']);
      expect(focado<VnBotao>()?.texto, 'Dois');
      await tecla(t, LogicalKeyboardKey.arrowDown);
      await tecla(t, LogicalKeyboardKey.enter);
      expect(toques, ['dois', 'tres']);
    });

    for (final p in [TargetPlatform.android]) {
      testar('no Android (TV): cursor não destaca e o toque não muda o foco', (t) async {
        await prepararTela(t, tv: true);
        final toques = <String>[];
        await t.pumpWidget(itens(toques));
        await t.pump(const Duration(milliseconds: 300));
        final m = await t.createGesture(kind: PointerDeviceKind.mouse);
        await m.addPointer(location: t.getCenter(find.text('Dois')));
        addTearDown(m.removePointer);
        await t.pump(const Duration(milliseconds: 300));
        expect(aneis(t), [true, false, false, false]);
        await t.tap(find.text('Dois'));
        await t.pump(const Duration(milliseconds: 300));
        expect(toques, ['dois']);
        expect(focado<VnBotao>()?.texto, 'Um');
      }, p: p);
    }

    for (final (nome, naPagina) in [('sozinha: a roda anda na fileira', false), ('numa página que rola: a roda rola a página', true)]) {
      testar('fileira horizontal $nome', (t) async {
        await prepararTela(t, tv: true);
        final h = ScrollController(), v = ScrollController();
        final fileira = SizedBox(
          height: 100,
          child: ListView(controller: h, scrollDirection: Axis.horizontal, children: [for (var i = 0; i < 40; i++) SizedBox(width: 100, child: Text('$i'))]),
        );
        await t.pumpWidget(app(naPagina ? ListView(controller: v, children: [fileira, const SizedBox(height: 3000)]) : Align(alignment: Alignment.topLeft, child: fileira)));
        final mouse = TestPointer(9, PointerDeviceKind.mouse)..hover(const Offset(300, 50));
        await t.sendEventToBinding(mouse.scroll(const Offset(0, 20)));
        await t.pump();
        expect((h.offset, naPagina ? v.offset : 0), naPagina ? (0, 20) : (20, 0));
        await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await t.sendEventToBinding(mouse.scroll(const Offset(0, 40)));
        await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await t.pump();
        expect(h.offset, naPagina ? 40 : 60);
      });
    }
  });

  testar('campos dos formulários: Tab sai do campo em edição sem perder o foco', (t) async {
    await prepararTela(t, tv: true);
    final a = TextEditingController(), b = TextEditingController();
    var enviou = 0;
    await t.pumpWidget(ProviderScope(
      overrides: [isTvProvider.overrideWithValue(true)],
      child: app(Column(children: [
        TvTextField(controller: a, rotulo: 'A', autofocus: true),
        TvTextField(controller: b, rotulo: 'B', acao: TextInputAction.done, onSubmitted: (_) => enviou++),
        VnBotao(texto: 'Entrar', onTap: () {}),
      ])),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await tecla(t, LogicalKeyboardKey.enter); // começa a editar A
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'campo-interno');
    await tecla(t, LogicalKeyboardKey.tab);
    expect(focado<TvTextField>()?.rotulo, 'B');
    await tecla(t, LogicalKeyboardKey.enter);
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'campo-interno');
    // O Enter não é mais engolido pelo app: chega ao campo, que confirma.
    expect(await t.sendKeyEvent(LogicalKeyboardKey.enter), isFalse);
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump(const Duration(milliseconds: 300));
    expect(enviou, 1);
    expect(focado<TvTextField>()?.rotulo, 'B');
    // Clicar no vazio durante a edição não deixa a tela sem foco.
    await tecla(t, LogicalKeyboardKey.enter);
    await t.tapAt(const Offset(900, 600), kind: PointerDeviceKind.mouse);
    await t.pump(const Duration(milliseconds: 300));
    expect(focado<TvTextField>()?.rotulo, 'B');
    await tecla(t, LogicalKeyboardKey.arrowDown);
    expect(focado<VnBotao>()?.texto, 'Entrar');
  });

  group('Android sem mudança', () {
    testar('TV: teclas da tela com o foco na letra A, mesmo com a opção gravada', (t) async {
      for (final opcao in [false, true]) {
        await abrirBusca(t, teclas: opcao);
        expect(letraA, findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        expect(find.text('Digite com o controle…'), findsOneWidget);
        await tecla(t, LogicalKeyboardKey.select);
        expect(ctrl.text, 'A');
        await tecla(t, LogicalKeyboardKey.backspace);
        expect((ctrl.text, naBusca()), ('A', true));
        await t.pumpWidget(const SizedBox());
      }
    }, p: TargetPlatform.android);

    testar('celular: o campo não abre focado e não há teclas na tela', (t) async {
      await abrirBusca(t, tv: false, teclas: true);
      expect(t.widget<TextField>(find.byType(TextField)).autofocus, isFalse);
      expect(letraA, findsNothing);
    }, p: TargetPlatform.android);
  });

  test('a opção das teclas vem desligada e fica gravada', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    expect(c.read(settingsProvider).teclasNaBusca, isFalse);
    await c.read(settingsProvider.notifier).atualizar(c.read(settingsProvider).copyWith(teclasNaBusca: true));
    c.invalidate(settingsProvider);
    expect(c.read(settingsProvider).teclasNaBusca, isTrue);
  });
}
