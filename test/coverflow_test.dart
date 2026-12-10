import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

  /// Posição X (translateX) do cartão [k] agora.
  double xDo(WidgetTester t, int k) => t
      .widget<Transform>(find.descendant(of: find.byKey(ValueKey<int>(k)), matching: find.byType(Transform)).first)
      .transform
      .getTranslation()
      .x;

  testWidgets('carrossel: com "Remover animações" do sistema a troca ainda leva 550 ms', (t) async {
    // O que o Android liga com "Remover animações" / escala de animação desligada.
    debugSemanticsDisableAnimations = true;
    try {
      await t.pumpWidget(_app(_itens));
      final passo = xDo(t, 1); // "Beta" está à direita
      expect(passo, greaterThan(0));
      await t.pump(VnAnim.autoCoverflow); // começa a troca
      await t.pump(const Duration(milliseconds: 100));
      final x100 = xDo(t, 1);
      await t.pump(const Duration(milliseconds: 175)); // 275 ms: metade do tempo
      final x275 = xDo(t, 1);
      // Sem a correção, 550 ms viravam ~27 ms e aqui o cartão já estaria no centro.
      expect(x100, inExclusiveRange(0.0, passo));
      expect(x275, inExclusiveRange(0.0, x100));
      expect(x275, greaterThan(0.5)); // ainda não chegou
      await t.pump(const Duration(milliseconds: 275)); // 550 ms
      expect(xDo(t, 1).abs(), lessThan(0.5));
    } finally {
      debugSemanticsDisableAnimations = null;
    }
  });

  testWidgets('carrossel: com 7 filmes, o cartão escondido não é recriado ao entrar em cena', (t) async {
    final sete = [for (var i = 0; i < 7; i++) VnDestaque(id: '$i', titulo: 'Filme $i')];
    await t.pumpWidget(_app(sete));
    // Com o central em 0, o "Filme 3" (+3) está invisível; depois da troca ele vai para +2.
    final antes = _imagemDe(t, 'Filme 3');
    await t.pump(VnAnim.autoCoverflow);
    await t.pump(VnAnim.coverflow);
    expect(identical(_imagemDe(t, 'Filme 3'), antes), isTrue);
  });

  test('controles de animação do app ignoram o encurtamento do sistema', () {
    final c = vnControlador(const TestVSync(), duracao: VnAnim.coverflow);
    expect(c.animationBehavior, AnimationBehavior.preserve);
    c.dispose();
  });
}
