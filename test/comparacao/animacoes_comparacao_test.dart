@Tags(['comparacao'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/constants.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/features/conteudo/vn_dados.dart';
import 'package:vnexus_tv/features/demo/dados_demo.dart';
import 'package:vnexus_tv/features/inicio/inicio_screen.dart';
import 'package:vnexus_tv/features/player/widgets_vod.dart';
import 'package:vnexus_tv/features/splash/splash_screen.dart';

import '../golden/golden_utils.dart';

/// Quadros do app nos mesmos instantes do protótipo (0%, 10% … 100%), para os
/// GIFs lado a lado de `docs/comparacao/animacoes/`.
///
/// Gerar: `flutter test --run-skipped --tags comparacao --update-goldens test/comparacao`
/// Depois: `python tool/comparacao_animacoes/montar_gifs.py`
const _saida = '../../docs/comparacao/animacoes/quadros/app';
final _kQuadro = GlobalKey(debugLabel: 'quadro');
final _kAlvo = GlobalKey(debugLabel: 'alvo');

Widget _app(Widget filho, {required bool tv, bool telaCheia = false, Color fundo = VnCor.app}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: construirTema(CorDestaque.magenta.cor),
  scrollBehavior: const VnRolagem(),
  home: MediaQuery(
    data: MediaQueryData(size: tv ? tamTv : tamCelular, devicePixelRatio: 1),
    child: VnModo(
      tv: tv,
      child: Scaffold(
        backgroundColor: fundo,
        body: telaCheia
            ? RepaintBoundary(key: _kQuadro, child: filho)
            : Center(child: RepaintBoundary(key: _kQuadro, child: filho)),
      ),
    ),
  ),
);

Future<void> _preparar(WidgetTester t, {required bool tv}) async {
  await prepararTela(t, tv: tv);
  t.view.devicePixelRatio = 1;
  final tam = tv ? tamTv : tamCelular;
  t.view.physicalSize = tam;
}

/// Opacidade e matriz do [alvo] (ou do primeiro com opacidade dentro do quadro).
/// Quando o item medido não tem a chave [_kAlvo] (ex.: a `.tip` do menu).
Finder? _alvoValores;

Map<String, Object?> _valores(WidgetTester t) {
  final m = <String, Object?>{};
  final alvo = _alvoValores != null ? t.renderObject(_alvoValores!) : _kAlvo.currentContext?.findRenderObject();
  final raiz = _kQuadro.currentContext!.findRenderObject()!;
  final r = alvo ?? raiz;
  double? op;
  void busca(RenderObject o) {
    if (op != null) return;
    if (o is RenderOpacity) op = o.opacity;
    if (o is RenderAnimatedOpacity) op = o.opacity.value;
    o.visitChildren(busca);
  }

  // Opacidade: do alvo para cima (ancestrais) e, se não houver, para baixo.
  var a = r.parent;
  var acumulada = 1.0;
  var achou = false;
  while (a != null && a != raiz.parent) {
    if (a is RenderOpacity) {
      acumulada *= a.opacity;
      achou = true;
    }
    if (a is RenderAnimatedOpacity) {
      acumulada *= a.opacity.value;
      achou = true;
    }
    a = a.parent;
  }
  if (!achou) busca(r);
  m['opacidade'] = double.parse((achou ? acumulada : (op ?? 1)).toStringAsFixed(4));
  if (r is RenderBox && r.hasSize) {
    final mt = r.getTransformTo(raiz);
    // Escala pela largura do retângulo transformado (vale para Transform e AnimatedScale).
    final ret = MatrixUtils.transformRect(mt, Offset.zero & r.size);
    m['escala'] = double.parse((r.size.width == 0 ? 1 : ret.width / r.size.width).toStringAsFixed(4));
    m['x'] = double.parse(mt.getTranslation().x.toStringAsFixed(2));
    m['y'] = double.parse(mt.getTranslation().y.toStringAsFixed(2));
  }
  return m;
}

/// Captura 11 quadros: chama [gatilho] em t=0 e avança [dur]/10 entre eles.
Future<void> _quadros(
  WidgetTester t,
  String item,
  Duration dur, {
  Future<void> Function()? gatilho,
  Finder? recorte,
  Finder? medir,
  Finder? regiao,
  double pad = 0,
}) async {
  if (medir != null) _alvoValores = medir;
  if (gatilho != null) await gatilho();
  await t.pump(); // primeiro quadro da animação (t = 0)
  final valores = <Map<String, Object?>>[];
  final alvo = recorte ?? find.byKey(_kQuadro);
  for (var k = 0; k <= 10; k++) {
    if (k > 0) await t.pump(dur ~/ 10);
    valores.add({'k': k, 'ms': dur.inMilliseconds * k ~/ 10, ..._valores(t), if (regiao != null) 'regiao': _regiao(t, regiao, pad)});
    await expectLater(alvo, matchesGoldenFile('$_saida/$item/${k.toString().padLeft(2, '0')}.png'));
  }
  final f = File('docs/comparacao/animacoes/quadros/app/$item/valores.json');
  f.parent.createSync(recursive: true);
  f.writeAsStringSync(const JsonEncoder.withIndent(' ').convert({'item': item, 'dur': dur.inMilliseconds, 'valores': valores}));
  _alvoValores = null;
}

/// Mesma região do `clip` do protótipo (retângulo do alvo + [pad]), em px do quadro.
/// O `montar_gifs.py` recorta o quadro do app nela antes de comparar.
List<double> _regiao(WidgetTester t, Finder f, double pad) {
  final raiz = _kQuadro.currentContext!.findRenderObject()!;
  final r = t.renderObject<RenderBox>(f.first);
  final ret = MatrixUtils.transformRect(r.getTransformTo(raiz), Offset.zero & r.size).inflate(pad);
  return [for (final v in [ret.left < 0 ? 0.0 : ret.left, ret.top < 0 ? 0.0 : ret.top, ret.width, ret.height]) double.parse(v.toStringAsFixed(1))];
}

FocusNode _noDe(WidgetTester t, Finder f) =>
    Focus.of(t.element(find.descendant(of: f, matching: find.byType(GestureDetector)).first));

void main() {
  testWidgets('splash-pop', (t) async {
    await _preparar(t, tv: true);
    // Decodifica o logo antes (o pop começa já com a imagem pronta).
    await t.pumpWidget(_app(Image.asset(AppConst.logo), tv: true));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await t.pump();
    await t.pumpWidget(_app(const VnSplash(key: ValueKey('s')), tv: true, telaCheia: true));
    await _quadros(t, 'splash-pop', VnAnim.splashPop, medir: find.byType(ClipRRect).first);
  });

  testWidgets('splash-ld', (t) async {
    await _preparar(t, tv: true);
    await t.pumpWidget(_app(const Padding(padding: EdgeInsets.all(20), child: VnBarraCarregando()), tv: true));
    await _quadros(t, 'splash-ld', VnAnim.splashBarra);
  });

  testWidgets('foco-tv', (t) async {
    await _preparar(t, tv: true);
    await t.pumpWidget(_app(
      Padding(
        padding: const EdgeInsets.all(40),
        child: VnPosterCard(key: _kAlvo, titulo: 'Órbita Silenciosa', capa: null, rotulo: 'FILME', tv: true, largura: 150, favorito: true, onFavoritar: () {}, onTap: () {}),
      ),
      tv: true,
    ));
    await _quadros(t, 'foco-tv', VnAnim.foco, medir: find.byType(VnAnelFoco).first, gatilho: () async => _noDe(t, find.byType(VnPosterCard)).requestFocus());
  });

  testWidgets('foco-botao-tv', (t) async {
    await _preparar(t, tv: true);
    await t.pumpWidget(_app(
      Padding(
        padding: const EdgeInsets.all(40),
        child: VnBotao(key: _kAlvo, texto: 'Minha lista', icone: Icons.add_rounded, onTap: () {}),
      ),
      tv: true,
    ));
    await _quadros(t, 'foco-botao-tv', VnAnim.foco, gatilho: () async => _noDe(t, find.byType(VnBotao)).requestFocus());
  });

  for (final (item, dur) in [('carrossel', VnAnim.coverflow), ('pontos-carrossel', VnAnim.pontos)]) {
    testWidgets(item, (t) async {
      await _preparar(t, tv: false);
      await t.pumpWidget(_app(
        SizedBox(
          width: 390,
          child: VnCoverflow(itens: DadosDemo.filmes.take(7).map(vnDestaqueFilme).toList(), onAbrir: (_) {}, autoplay: false),
        ),
        tv: false,
      ));
      await t.pump(const Duration(seconds: 1));
      await _quadros(t, item, dur, gatilho: () async {
        final g = await t.startGesture(const Offset(260, 300));
        await g.moveBy(const Offset(-60, 0));
        await g.up();
      });
    });
  }

  testWidgets('ao-vivo-pulse', (t) async {
    await _preparar(t, tv: true);
    await t.pumpWidget(_app(const Padding(padding: EdgeInsets.all(8), child: VnAoVivo()), tv: true));
    await _quadros(t, 'ao-vivo-pulse', VnAnim.pulsoAoVivo);
  });

  testWidgets('cursor-busca', (t) async {
    await _preparar(t, tv: true);
    await t.pumpWidget(_app(
      Container(
        width: 400,
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: const Color(0x12FFFFFF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: VnCor.linha),
        ),
        child: Row(children: [
          const Icon(Icons.search_rounded, size: 20),
          const SizedBox(width: 12),
          Text('neon', style: VnTipo.sora(16)),
          const SizedBox(width: 4),
          VnPulso(duracao: VnAnim.pulsoCursor, child: Container(width: 2, height: 22, color: AppColors.magenta)),
        ]),
      ),
      tv: true,
    ));
    await _quadros(t, 'cursor-busca', VnAnim.pulsoCursor);
  });

  testWidgets('ken-burns', (t) async {
    await _preparar(t, tv: true);
    await t.pumpWidget(_app(
      SizedBox(width: 584, height: 328, child: VnVideoFalso(child: VnArte(key: _kAlvo, nome: 'Neon News', mostrarTitulo: false))),
      tv: true,
    ));
    await _quadros(t, 'ken-burns', VnAnim.kenBurns);
  });

  testWidgets('toast', (t) async {
    await _preparar(t, tv: false);
    final v = ValueNotifier(false);
    await t.pumpWidget(_app(
      Padding(
        padding: const EdgeInsets.all(30),
        child: ValueListenableBuilder(
          valueListenable: v,
          builder: (_, on, _) => VnToastCaixa(key: _kAlvo, texto: 'Adicionado à Minha lista', visivel: on),
        ),
      ),
      tv: false,
    ));
    await _quadros(t, 'toast', VnAnim.toast, medir: find.text('Adicionado à Minha lista'), gatilho: () async => v.value = true);
  });

  testWidgets('chave-tg', (t) async {
    await _preparar(t, tv: true);
    final v = ValueNotifier(true);
    await t.pumpWidget(_app(
      SizedBox(
        width: 600,
        child: ValueListenableBuilder(
          valueListenable: v,
          builder: (_, on, _) => VnLinhaConfig(titulo: 'Prévia com som', valor: on, onChanged: (_) {}),
        ),
      ),
      tv: true,
    ));
    await _quadros(t, 'chave-tg', VnAnim.chave, regiao: find.byType(AnimatedContainer), pad: 10, gatilho: () async => v.value = false);
  });

  testWidgets('dica-menu', (t) async {
    await _preparar(t, tv: true);
    const nav = [
      VnItemNav('Busca', Icons.search_rounded),
      VnItemNav('Início', Icons.home_outlined, iconeAtivo: Icons.home_rounded),
      VnItemNav('TV ao vivo', Icons.live_tv_outlined),
      VnItemNav('Guia', Icons.event_note_outlined),
    ];
    await t.pumpWidget(_app(
      Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(width: 260, height: 720, child: Row(children: [VnRail(itens: nav, selecionado: 1, onSelecionar: (_) {})])),
      ),
      tv: true,
      telaCheia: true,
    ));
    await _quadros(t, 'dica-menu', VnAnim.dicaMenu, medir: find.byType(AnimatedOpacity).at(2), gatilho: () async => _noDe(t, find.byType(VnFoco).at(2)).requestFocus());
  });

  for (final tv in [true, false]) {
    final item = tv ? 'gaveta-tv' : 'gaveta-celular';
    testWidgets(item, (t) async {
      await _preparar(t, tv: tv);
      final k = GlobalKey();
      await t.pumpWidget(_app(SizedBox.expand(key: k), tv: tv, telaCheia: true, fundo: Colors.black));
      await _quadros(t, item, VnAnim.gaveta, recorte: find.byType(MaterialApp), medir: find.text('Velocidade'), gatilho: () async {
        mostrarGaveta<void>(
          k.currentContext!,
          tv: tv,
          builder: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Velocidade', style: VnTipo.unbounded(16)),
              const SizedBox(height: 16),
              for (final v in ['0.5x', '1x', '1.25x', '1.5x', '2x']) Padding(padding: const EdgeInsets.all(13), child: Text(v)),
            ],
          ),
        );
      });
    });
  }

  testWidgets('pular-abertura', (t) async {
    await _preparar(t, tv: true);
    final v = ValueNotifier(false);
    await t.pumpWidget(_app(
      ValueListenableBuilder(
        valueListenable: v,
        builder: (_, on, _) => Stack(children: [
          if (on) Positioned(right: 34, bottom: 128, child: BotaoPularAbertura(key: _kAlvo, rotulo: 'Pular abertura', onTap: () {})),
        ]),
      ),
      tv: true,
      telaCheia: true,
      fundo: Colors.black,
    ));
    await _quadros(t, 'pular-abertura', VnAnim.dinPular, medir: find.text('Pular abertura'), gatilho: () async => v.value = true);
  });

  testWidgets('ripple-10s', (t) async {
    await _preparar(t, tv: true);
    final v = ValueNotifier(false);
    await t.pumpWidget(_app(
      ValueListenableBuilder(
        valueListenable: v,
        builder: (_, on, _) => on ? const RippleSalto(esquerda: false, segundos: 10) : const SizedBox.expand(),
      ),
      tv: true,
      telaCheia: true,
      fundo: Colors.black,
    ));
    await _quadros(t, 'ripple-10s', VnAnim.ripple, medir: find.text('+10 s'), gatilho: () async => v.value = true);
  });

  testWidgets('giro-carregando', (t) async {
    await _preparar(t, tv: true);
    await t.pumpWidget(_app(const Padding(padding: EdgeInsets.all(12), child: VnGiro()), tv: true, fundo: Colors.black));
    await _quadros(t, 'giro-carregando', VnAnim.giro);
  });

  testWidgets('wipe-contagem', (t) async {
    await _preparar(t, tv: true);
    await t.pumpWidget(_app(
      CartaoProximoEpisodio(titulo: 'T1:E2 · Ponto Cego', contagem: 10, onProximo: (_) {}, onAssistirCreditos: () {}),
      tv: true,
      fundo: Colors.black,
    ));
    await _quadros(t, 'wipe-contagem', const Duration(seconds: 10), regiao: find.ancestor(of: find.byType(FractionallySizedBox), matching: find.byType(ClipRRect)), pad: 10);
  });

  testWidgets('destaque-tv', (t) async {
    await _preparar(t, tv: true);
    final base = DateTime.utc(2026, 11, 26, 21, 30);
    final inicio = DadosInicio(
      filmes: DadosDemo.filmes,
      series: DadosDemo.series,
      continuar: DadosDemo.continuar,
      aoVivo: DadosDemo.canais.take(6).toList(),
      agora: DadosDemo.agora(base),
      favFilmes: DadosDemo.favoritosFilmes,
      favSeries: DadosDemo.favoritosSeries,
      categoriasFilmes: DadosDemo.categoriasFilmes,
      categoriasSeries: DadosDemo.categoriasSeries,
      categoriasAoVivo: DadosDemo.categoriasCanais.entries.map((e) => (e.key, e.value)).toList(),
    );
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTouch;
    await t.pumpWidget(_app(
      InicioView(
        dados: inicio,
        tv: true,
        aba: 0,
        autoplay: true,
        agoraRef: base,
        onBuscar: () {},
        onPerfil: () {},
        onFecharAviso: () {},
        onRenovar: () {},
      ),
      tv: true,
      telaCheia: true,
    ));
    // Tira o foco do texto do destaque (com foco ele não troca, como no protótipo).
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump(VnAnim.destaqueTv - const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 100));
    await _quadros(t, 'destaque-tv', VnAnim.destaqueFade, recorte: find.byType(MaterialApp));
  });
}
