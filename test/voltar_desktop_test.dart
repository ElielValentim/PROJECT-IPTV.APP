import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vnexus_tv/core/device/janela.dart';
import 'package:vnexus_tv/core/tv/voltar_desktop.dart';

/// Esc como Voltar só no computador; na TV e no celular nada muda.
void main() {
  Future<void> abrir(WidgetTester t) async {
    await t.pumpWidget(MaterialApp(
      builder: (_, child) => VoltarDesktop(child: child!),
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: TextButton(
              autofocus: true,
              onPressed: () => Navigator.of(ctx).push(MaterialPageRoute<void>(
                builder: (ctx2) => Scaffold(
                  body: Column(children: [
                    TextButton(autofocus: true, onPressed: () {}, child: const Text('Página 2')),
                    TextButton(
                      onPressed: () => showDialog<void>(
                        context: ctx2,
                        builder: (_) => AlertDialog(
                          content: TextButton(autofocus: true, onPressed: () {}, child: const Text('Diálogo')),
                        ),
                      ),
                      child: const Text('Abrir diálogo'),
                    ),
                  ]),
                ),
              )),
              child: const Text('Página 1'),
            ),
          ),
        ),
      ),
    ));
    await t.tap(find.text('Página 1'));
    await t.pumpAndSettle();
    expect(find.text('Página 2'), findsOneWidget);
  }

  /// Roda o corpo com a plataforma trocada e a devolve antes do fim do teste
  /// (o Flutter confere isso antes do addTearDown).
  Future<void> em(TargetPlatform p, WidgetTester t, Future<void> Function() corpo) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('br.com.vnexustv/janela'), (_) async => null);
    debugDefaultTargetPlatformOverride = p;
    try {
      await corpo();
    } finally {
      if (Janela.ligada) await Janela.telaCheia(false);
      debugDefaultTargetPlatformOverride = null;
    }
  }

  Future<void> esc(WidgetTester t) async {
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pumpAndSettle();
  }

  testWidgets('Windows: Esc volta uma página', (t) async {
    await em(TargetPlatform.windows, t, () async {
      await abrir(t);
      await esc(t);
      expect(find.text('Página 2'), findsNothing);
      expect(find.text('Página 1'), findsOneWidget);
    });
  });

  testWidgets('Windows: com diálogo aberto, Esc fecha só o diálogo', (t) async {
    await em(TargetPlatform.windows, t, () async {
      await abrir(t);
      await t.tap(find.text('Abrir diálogo'));
      await t.pumpAndSettle();
      expect(find.text('Diálogo'), findsOneWidget);
      await esc(t);
      expect(find.text('Diálogo'), findsNothing);
      expect(find.text('Página 2'), findsOneWidget);
    });
  });

  testWidgets('Windows: em tela cheia, o 1º Esc sai da tela cheia e o 2º volta', (t) async {
    await em(TargetPlatform.windows, t, () async {
      await abrir(t);
      await Janela.telaCheia(true);
      expect(Janela.ligada, isTrue);
      await esc(t);
      expect(Janela.ligada, isFalse);
      expect(find.text('Página 2'), findsOneWidget);
      await esc(t);
      expect(find.text('Página 1'), findsOneWidget);
    });
  });

  testWidgets('Android (TV e celular): Esc não muda nada', (t) async {
    await em(TargetPlatform.android, t, () async {
      await abrir(t);
      await esc(t);
      expect(find.text('Página 2'), findsOneWidget);
    });
  });

  testWidgets('Windows com go_router: Esc volta como o Voltar do sistema', (t) async {
    await em(TargetPlatform.windows, t, () async {
      final rotas = GoRouter(routes: [
        GoRoute(
          path: '/',
          builder: (ctx, _) => Scaffold(
            body: TextButton(autofocus: true, onPressed: () => ctx.push('/b'), child: const Text('Rota A')),
          ),
        ),
        GoRoute(
          path: '/b',
          builder: (_, _) => Scaffold(
            body: TextButton(autofocus: true, onPressed: () {}, child: const Text('Rota B')),
          ),
        ),
      ]);
      addTearDown(rotas.dispose);
      await t.pumpWidget(MaterialApp.router(
        routerConfig: rotas,
        builder: (_, child) => VoltarDesktop(child: child!),
      ));
      await t.pumpAndSettle();
      await t.tap(find.text('Rota A'));
      await t.pumpAndSettle();
      expect(find.text('Rota B'), findsOneWidget);
      await esc(t);
      expect(find.text('Rota B'), findsNothing);
      expect(find.text('Rota A'), findsOneWidget);
    });
  });
}
