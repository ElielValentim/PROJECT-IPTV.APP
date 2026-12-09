import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';

Widget _app(List<VnDestaque> itens) => MaterialApp(
  theme: construirTema(CorDestaque.magenta.cor),
  home: Scaffold(
    body: SingleChildScrollView(
      child: Column(children: [VnCoverflow(itens: itens, onAbrir: (_) {}), const Text('Continuar assistindo')]),
    ),
  ),
);

const _itens = [
  VnDestaque(id: 'a', titulo: 'Alfa', ano: 2026, genero: 'Ação', nota: 7),
  VnDestaque(id: 'b', titulo: 'Beta'), // sem ano
  VnDestaque(id: 'c', titulo: 'Gama', ano: 2024),
  VnDestaque(id: 'd', titulo: 'Delta', ano: 2025),
  VnDestaque(id: 'e', titulo: 'Épsilon', ano: 2023),
];

/// Elemento do VnImagem que mostra [nome] (a arte de fallback usa o título).
Element _imagemDe(WidgetTester t, String nome) =>
    t.element(find.byWidgetPredicate((w) => w is VnImagem && w.nome == nome));

void main() {
  testWidgets('carrossel: cada cartão continua com o mesmo filme durante a troca', (t) async {
    await t.pumpWidget(_app(_itens));
    final antes = {for (final x in _itens) x.titulo: _imagemDe(t, x.titulo)};
    // Troca automática (4,5 s) e meio da animação (.55 s).
    await t.pump(VnAnim.autoCoverflow);
    await t.pump(const Duration(milliseconds: 250));
    for (final x in _itens) {
      // Mesmo Element = a imagem não foi trocada nem recarregada (o tranco do celular).
      expect(identical(_imagemDe(t, x.titulo), antes[x.titulo]), isTrue, reason: x.titulo);
    }
    await t.pump(const Duration(milliseconds: 400));
  });

  testWidgets('carrossel: a fileira de baixo não pula quando o filme não tem ano', (t) async {
    await t.pumpWidget(_app(_itens));
    final y0 = t.getTopLeft(find.text('Continuar assistindo')).dy;
    await t.pump(VnAnim.autoCoverflow); // vai para "Beta", sem ano
    await t.pump(VnAnim.coverflow);
    expect(find.text('Beta'), findsWidgets);
    expect(t.getTopLeft(find.text('Continuar assistindo')).dy, y0);
  });
}
