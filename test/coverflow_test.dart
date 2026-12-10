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


  /// Escala do cartão [k] agora (sem rotação, `entry(0,0)` é a escala).
  double escalaDo(WidgetTester t, int k) => t
      .widget<Transform>(find.descendant(of: find.byKey(ValueKey<int>(k)), matching: find.byType(Transform)).first)
      .transform
      .entry(0, 0);

  /// `brightness` do cartão [k] (1 − opacidade da camada preta).
  double brilhoDo(WidgetTester t, int k) {
    final camada = find.descendant(
      of: find.byKey(ValueKey<int>(k)),
      matching: find.byWidgetPredicate((w) => w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).color != null),
    );
    if (camada.evaluate().isEmpty) return 1;
    return 1 - (t.widget<DecoratedBox>(camada.first).decoration as BoxDecoration).color!.a;
  }

  bool temDesfoque(WidgetTester t, int k) => t
      .widget<ImageFiltered>(find.descendant(of: find.byKey(ValueKey<int>(k)), matching: find.byType(ImageFiltered)))
      .enabled;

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

  group('estilo do exemplo do Eliel (fora do protótipo)', () {
    const largura = 200.0; // VnTam.coverflow.width
    double curva(int ms) => VnAnim.curvaCoverflow.transform(ms / 550);
    double ease(int ms) => Curves.ease.transform((ms / 500).clamp(0.0, 1.0));

    test('posições finais: centro reto e inteiro, laterais menores, escuras e desfocadas', () {
      final c = VnCfEstado.para(0, passo: 118, largura: largura);
      expect([c.x, c.rot, c.escala, c.brilho, c.desfoque, c.opacidade], [0, 0, 1, 1, 0, 1]);
      final d = VnCfEstado.para(1, passo: 118, largura: largura);
      expect(d.x, 100); // sobreposto pela metade
      expect(d.rot, 0);
      expect(d.escala, closeTo(.92, 1e-9));
      expect(d.brilho, closeTo(.7, 1e-9));
      expect(d.desfoque, 4);
      expect(VnCfEstado.para(-2, passo: 118, largura: largura).desfoque, 8);
      expect(VnCfEstado.para(3, passo: 118, largura: largura).opacidade, 0);
      // O 3D do protótipo continua disponível.
      expect(VnCfEstado.para(1, passo: 118, largura: largura, estilo: VnCfEstilo.prototipo).rot, -28);
    });

    Future<void> conferirTroca(WidgetTester t) async {
      await t.pumpWidget(_app(_itens));
      expect(xDo(t, 1), closeTo(100, .5));
      await t.pump(VnAnim.autoCoverflow); // início da troca (0 ms)
      var ant = 0;
      for (final ms in [0, 100, 275, 550]) {
        await t.pump(Duration(milliseconds: ms - ant));
        ant = ms;
        final esperado = VnCfEstado.lerp(
          VnCfEstado.para(1, passo: 118, largura: largura),
          VnCfEstado.para(0, passo: 118, largura: largura),
          curva(ms),
          ease(ms),
        );
        expect(xDo(t, 1), closeTo(100 * (1 - curva(ms)), .5), reason: '$ms ms');
        expect(escalaDo(t, 1), closeTo(esperado.escala, 1e-3), reason: '$ms ms');
        expect(brilhoDo(t, 1), closeTo(esperado.brilho, 1e-3), reason: '$ms ms');
        expect(temDesfoque(t, 1), esperado.desfoque > .05, reason: '$ms ms');
      }
      // Em 550 ms: centro inteiro; o que saiu (0) está à esquerda, menor, escuro e desfocado.
      expect(escalaDo(t, 1), closeTo(1, 1e-6));
      expect(brilhoDo(t, 1), 1);
      expect(temDesfoque(t, 1), isFalse);
      expect(xDo(t, 0), closeTo(-100, .5));
      expect(escalaDo(t, 0), closeTo(.92, 1e-3));
      expect(brilhoDo(t, 0), closeTo(.7, 1e-3));
      expect(temDesfoque(t, 0), isTrue);
    }

    testWidgets('troca: valores em 0, 100, 275 e 550 ms', conferirTroca);

    testWidgets('troca com o sistema "sem animações": mesmos valores, não pula para o fim', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      // Prova de que o "sem animações" está valendo: um controle comum encurta para 5%.
      final comum = AnimationController(vsync: const TestVSync(), duration: VnAnim.coverflow)..forward();
      await t.pump();
      await t.pump(const Duration(milliseconds: 40));
      expect(comum.isCompleted, isTrue);
      comum.dispose();
      await conferirTroca(t);
    });
  });
}
