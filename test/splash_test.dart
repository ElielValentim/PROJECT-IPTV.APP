import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/features/splash/splash_screen.dart';

Widget _app(Widget filho) => MaterialApp(
  theme: construirTema(CorDestaque.magenta.cor),
  home: Scaffold(body: filho),
);

/// Nenhuma caixa com sombra (o brilho em retângulo que apareceu na v1.0.7).
bool _temCaixaComSombra(WidgetTester t) => t
    .widgetList<DecoratedBox>(find.byType(DecoratedBox))
    .any((d) => d.decoration is BoxDecoration && ((d.decoration as BoxDecoration).boxShadow?.isNotEmpty ?? false));

void main() {
  testWidgets('splash: brilho do logo segue o desenho, sem caixa', (t) async {
    await t.pumpWidget(_app(const VnSplash()));
    await t.pump(VnAnim.splashPop);
    await t.pump();
    expect(_temCaixaComSombra(t), isFalse);
    // Cópia do logo pintada de rosa (srcIn) e desfocada atrás do original.
    expect(find.byType(ColorFiltered), findsOneWidget);
    expect(find.byType(ImageFiltered), findsOneWidget);
  });

  testWidgets('splash com "Reduzir animações": sem desfoque e sem caixa', (t) async {
    await t.pumpWidget(_app(const VnSplash(reduzirAnimacoes: true)));
    // Início (desfoque no normal), metade (troca para o brilho) e fim.
    for (final passo in [100, 500, 600]) {
      await t.pump(Duration(milliseconds: passo));
      expect(_temCaixaComSombra(t), isFalse);
      expect(find.byType(ImageFiltered), findsNothing);
    }
    // O logo continua lá, inteiro.
    expect(find.byType(Image), findsOneWidget);
  });
}
