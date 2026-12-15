import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/core/tv/foco_rail.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/data/iptv/modelos.dart';
import 'package:vnexus_tv/features/ao_vivo/ao_vivo_screen.dart';
import 'package:vnexus_tv/features/busca/busca_screen.dart';
import 'package:vnexus_tv/features/configuracoes/configuracoes_screen.dart';
import 'package:vnexus_tv/features/conteudo/detalhe_view.dart';
import 'package:vnexus_tv/features/conteudo/vn_dados.dart';
import 'package:vnexus_tv/features/demo/dados_demo.dart';
import 'package:vnexus_tv/features/filmes/vod_screen.dart';
import 'package:vnexus_tv/features/guia/guia_screen.dart';
import 'package:vnexus_tv/features/inicio/inicio_screen.dart';
import 'package:vnexus_tv/features/minha_lista/minha_lista_screen.dart';

import 'golden/golden_utils.dart';

/// PROMPT L: na TV, a seta para a esquerda leva do conteúdo ao menu lateral e
/// a seta para a direita volta. O conteúdo fica num `Navigator` aninhado, como
/// no `ShellRoute` do app (cada página com o seu FocusScope).
void main() {
  final base = DateTime.utc(2026, 11, 26, 21, 30);
  const nav = [
    VnItemNav('Busca', Icons.search_rounded),
    VnItemNav('Início', Icons.home_outlined),
    VnItemNav('TV ao vivo', Icons.live_tv_outlined),
    VnItemNav('Guia', Icons.event_note_outlined),
    VnItemNav('Filmes', Icons.theaters_outlined),
    VnItemNav('Séries', Icons.video_library_outlined),
    VnItemNav('Minha lista', Icons.favorite_border_rounded),
    VnItemNav('Configurações', Icons.settings_outlined),
  ];

  Future<void> abrir(WidgetTester t, Widget tela, {List<Override> overrides = const []}) async {
    await prepararTela(t, tv: true);
    await t.pumpWidget(ProviderScope(
      overrides: [isTvProvider.overrideWithValue(true), ...overrides],
      child: appDemo(
        Scaffold(
          backgroundColor: VnCor.app,
          body: VnFundo(
            child: FocoRailTv(
              rail: VnRail(itens: nav, selecionado: 1, onSelecionar: (_) {}, onPerfil: () {}),
              conteudo: FocusTraversalGroup(
                child: Navigator(onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (_, _, _) => tela)),
              ),
            ),
          ),
        ),
        tv: true,
      ),
    ));
    await assentar(t);
  }

  FocusNode? foco() => FocusManager.instance.primaryFocus;
  bool noMenu(FocusNode? f) => f != null && f.rect.right <= VnEsp.railLargura + 1;

  List<FocusNode> doConteudo() => [
    for (final n in FocusManager.instance.rootScope.traversalDescendants)
      if (n.canRequestFocus && !n.skipTraversal && n is! FocusScopeNode && n.context != null &&
          n.rect.left > VnEsp.railLargura && n.rect.top >= 0 && n.rect.bottom <= tamTv.height)
        n,
  ];

  /// O primeiro item da tela: o mais à esquerda (e, empatado, o de cima).
  FocusNode primeiro() => (doConteudo()
        ..sort((a, b) {
          final l = a.rect.left.compareTo(b.rect.left);
          return l != 0 ? l : a.rect.top.compareTo(b.rect.top);
        }))
      .first;

  Future<void> tecla(WidgetTester t, LogicalKeyboardKey k) async {
    await t.sendKeyEvent(k);
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> idaEVolta(WidgetTester t) async {
    final inicio = primeiro();
    inicio.requestFocus();
    await t.pump(const Duration(milliseconds: 400));
    expect(foco(), inicio);
    await tecla(t, LogicalKeyboardKey.arrowLeft);
    expect(noMenu(foco()), isTrue, reason: 'esquerda a partir do primeiro item vai para o menu');
    await tecla(t, LogicalKeyboardKey.arrowRight);
    expect(foco(), inicio, reason: 'direita a partir do menu volta para o mesmo item');
  }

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
  Widget telaInicio() => InicioView(dados: inicio, tv: true, aba: 0, autoplay: false, agoraRef: base, onBuscar: () {}, onPerfil: () {});

  group('Início', () {
    testWidgets('"Assistir" → esquerda → menu na mesma altura → direita → "Assistir"', (t) async {
      await abrir(t, telaInicio());
      final assistir = foco()!;
      expect(assistir.rect.left, greaterThan(VnEsp.railLargura), reason: '"Assistir" com autofocus');
      await tecla(t, LogicalKeyboardKey.arrowLeft);
      final menu = foco()!;
      expect(noMenu(menu), isTrue);
      // O item do menu mais próximo na altura (regra do move() do protótipo).
      expect((menu.rect.center.dy - assistir.rect.center.dy).abs(), lessThan(58));
      await tecla(t, LogicalKeyboardKey.arrowDown);
      expect(noMenu(foco()), isTrue, reason: 'para baixo anda no menu');
      expect(foco()!.rect.top, greaterThan(menu.rect.top));
      await tecla(t, LogicalKeyboardKey.arrowRight);
      expect(foco(), assistir);
    });

    testWidgets('na fileira a seta anda entre os cartões e só sai no primeiro', (t) async {
      await abrir(t, telaInicio());
      await tecla(t, LogicalKeyboardKey.arrowDown);
      final linha = foco()!.rect.top;
      final cartoes = doConteudo().where((n) => (n.rect.top - linha).abs() < 1).toList()
        ..sort((a, b) => a.rect.left.compareTo(b.rect.left));
      expect(cartoes.length, greaterThan(2));
      cartoes[2].requestFocus();
      await t.pump(const Duration(milliseconds: 400));
      await tecla(t, LogicalKeyboardKey.arrowLeft);
      expect(foco()!.rect.left, closeTo(cartoes[1].rect.left, 1));
      expect(noMenu(foco()), isFalse);
      await tecla(t, LogicalKeyboardKey.arrowLeft);
      expect(noMenu(foco()), isFalse, reason: 'ainda não estava no primeiro cartão');
      final primeiroCartao = foco();
      await tecla(t, LogicalKeyboardKey.arrowLeft);
      expect(noMenu(foco()), isTrue);
      await tecla(t, LogicalKeyboardKey.arrowRight);
      expect(foco(), primeiroCartao);
    });
  });

  testWidgets('TV ao vivo', (t) async {
    final cont = <String, int>{};
    for (final c in DadosDemo.canais) {
      cont[c.categoriaId] = (cont[c.categoriaId] ?? 0) + 1;
    }
    await abrir(
      t,
      AoVivoView(
        tv: true,
        categorias: [
          CategoriaContada(catTodos, 'Todos', DadosDemo.canais.length),
          for (final e in DadosDemo.categoriasCanais.entries) CategoriaContada(e.key, e.value, cont[e.key] ?? 0),
        ],
        categoria: catTodos,
        dados: CanaisComEpg(DadosDemo.canais, DadosDemo.agora(base), favoritos: DadosDemo.favoritosCanais, categorias: DadosDemo.categoriasCanais),
        nomeLista: 'Lista Principal',
        focado: DadosDemo.canais[1],
        agoraRef: base,
        onBuscar: () {},
        onPerfil: () {},
        onGuia: () {},
      ),
    );
    await idaEVolta(t);
  });

  testWidgets('Guia', (t) async {
    final agora = DadosDemo.agora(base);
    await abrir(t, const GuiaScreen(), overrides: [
      categoriasAoVivoProvider.overrideWith((ref) async => [for (final e in DadosDemo.categoriasCanais.entries) (e.key, e.value)]),
      dadosGuiaProvider.overrideWith((ref, cat) async => DadosGuia(
            DadosDemo.canais,
            {for (final e in agora.entries) e.key: <ProgramaEpg>[e.value]},
            DateTime.now(),
            true,
          )),
    ]);
    await idaEVolta(t);
  });

  for (final filme in [true, false]) {
    testWidgets(filme ? 'Filmes' : 'Séries', (t) async {
      final cats = filme ? DadosDemo.categoriasFilmes : DadosDemo.categoriasSeries;
      await abrir(
        t,
        VodView(
          titulo: filme ? 'Filmes' : 'Séries',
          filme: filme,
          tv: true,
          autoplay: false,
          categorias: [(catTodosVod, 'Todos'), ...cats.entries.map((e) => (e.key, e.value))],
          categoria: catTodosVod,
          itens: filme
              ? [for (final f in DadosDemo.filmes) ItemVod(f.extId, f.nome, f.capa, f.nota, f.ano, f.categoriaId)]
              : [for (final s in DadosDemo.series) ItemVod(s.extId, s.nome, s.capa, s.nota, s.ano, s.categoriaId)],
          favoritos: filme ? DadosDemo.favoritosFilmes : DadosDemo.favoritosSeries,
          destaques: [
            if (filme)
              for (final f in DadosDemo.filmes.take(7)) vnDestaqueFilme(f, categoria: cats[f.categoriaId])
            else
              for (final s in DadosDemo.series) vnDestaqueSerie(s, categoria: cats[s.categoriaId]),
          ],
          onBuscar: () {},
          onPerfil: () {},
        ),
      );
      await idaEVolta(t);
      // Carrossel de destaques: a seta anda entre os cartões e só sai para o menu no primeiro.
      final cf = Focus.of(t.element(find.descendant(of: find.byType(VnCoverflow), matching: find.byType(Stack)).first));
      cf.requestFocus();
      await t.pump(const Duration(milliseconds: 400));
      await tecla(t, LogicalKeyboardKey.arrowRight);
      await t.pump(const Duration(seconds: 1));
      expect(foco(), cf);
      await tecla(t, LogicalKeyboardKey.arrowLeft);
      await t.pump(const Duration(seconds: 1));
      expect(foco(), cf, reason: 'do 2º cartão a esquerda volta ao 1º, sem sair do carrossel');
      await tecla(t, LogicalKeyboardKey.arrowLeft);
      expect(noMenu(foco()), isTrue, reason: 'no 1º cartão a esquerda vai para o menu');
      await tecla(t, LogicalKeyboardKey.arrowRight);
      expect(foco(), cf);
    });
  }

  testWidgets('Minha lista', (t) async {
    await abrir(
      t,
      MinhaListaView(
        tv: true,
        aba: 0,
        onAba: (_) {},
        onBuscar: () {},
        onPerfil: () {},
        agoraRef: base,
        dados: DadosMinhaLista(
          canais: DadosDemo.canais.where((c) => DadosDemo.favoritosCanais.contains(c.extId)).toList(),
          agora: DadosDemo.agora(base),
          filmes: DadosDemo.filmes.take(3).toList(),
          series: DadosDemo.series.take(2).toList(),
          continuar: DadosDemo.continuar,
        ),
      ),
    );
    await idaEVolta(t);
  });

  testWidgets('Busca', (t) async {
    await abrir(
      t,
      BuscaView(
        tv: true,
        controller: TextEditingController(),
        vozDisponivel: true,
        populares: const ['Futebol', 'Eclipse 9', 'Notícias'],
        aoVivo: DadosDemo.canais.take(3).toList(),
        agora: DadosDemo.agora(base),
        agoraRef: base,
        onPerfil: () {},
      ),
    );
    await idaEVolta(t);
  });

  testWidgets('Configurações', (t) async {
    await abrir(
      t,
      ConfiguracoesView(
        tv: true,
        secao: SecaoConfig.conta,
        onSecao: (_) {},
        onBuscar: () {},
        corpo: ContaView(
          tv: true,
          usuario: 'joao.silva',
          nome: 'João Silva',
          status: 'ATIVO',
          plano: 'Mensal',
          vencimento: '28/11',
          venceTexto: 'vence em 3 dias',
          telasEmUso: 1,
          telas: 2,
          listas: 2,
          aparelhos: const [('TV da Sala · Android TV', 'Este aparelho · agora', true)],
          onRenovar: () {},
          onSair: () {},
        ),
      ),
    );
    await idaEVolta(t);
  });

  for (final serie in [false, true]) {
    testWidgets('Detalhes de ${serie ? 'série' : 'filme'}', (t) async {
      final s = DadosDemo.series.first;
      await abrir(
        t,
        DetalheView(
          serie: serie,
          tv: true,
          titulo: s.nome,
          ano: s.ano,
          genero: 'Ficção',
          nota: s.nota,
          sinopse: s.sinopse,
          textoPrincipal: 'Assistir',
          onPrincipal: () {},
          onTrailer: () {},
          favorito: false,
          onFavoritar: () {},
          temporadas: serie ? const [1, 2] : const [],
          temporada: 1,
          episodios: [
            if (serie)
              for (final e in DadosDemo.episodios.where((e) => e.temporada == 1))
                EpisodioDetalhe(numero: e.numero, titulo: e.titulo, sinopse: e.sinopse, duracao: Duration(seconds: e.duracaoSeg!)),
          ],
          onVoltar: () {},
        ),
      );
      await idaEVolta(t);
    });
  }

  group('não quebra', () {
    testWidgets('quem trata a seta (player, carrossel) continua tratando', (t) async {
      var esquerdas = 0;
      final no = FocusNode(debugLabel: 'player');
      addTearDown(no.dispose);
      await abrir(
        t,
        Focus(
          focusNode: no,
          autofocus: true,
          onKeyEvent: (_, e) {
            if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.arrowLeft) {
              esquerdas++;
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: const SizedBox.expand(),
        ),
      );
      await tecla(t, LogicalKeyboardKey.arrowLeft);
      expect(esquerdas, 1);
      expect(foco(), no);
    });

    testWidgets('campo de texto em edição: a seta move o cursor, não vai ao menu', (t) async {
      final c = TextEditingController(text: 'abc');
      addTearDown(c.dispose);
      await abrir(t, Material(type: MaterialType.transparency, child: Center(child: SizedBox(width: 300, child: TextField(controller: c, autofocus: true)))));
      c.selection = const TextSelection.collapsed(offset: 2);
      await t.pump();
      await tecla(t, LogicalKeyboardKey.arrowLeft);
      expect(noMenu(foco()), isFalse);
      expect(c.selection.baseOffset, 1);
    });
  });

  test('regra do move() do protótipo: eixo + 3× o desvio', () {
    const atual = Rect.fromLTWH(200, 300, 100, 40);
    final candidatos = [
      ('alto', const Rect.fromLTWH(18, 100, 48, 48)),
      ('mesma altura', const Rect.fromLTWH(18, 296, 48, 48)),
      ('baixo', const Rect.fromLTWH(18, 500, 48, 48)),
      ('à direita', const Rect.fromLTWH(400, 300, 48, 48)),
    ];
    expect(maisProximoNaDirecao(atual, candidatos, TraversalDirection.left), 'mesma altura');
    expect(maisProximoNaDirecao(atual, candidatos, TraversalDirection.right), 'à direita');
    expect(maisProximoNaDirecao(atual, candidatos.take(1), TraversalDirection.down), isNull);
  });
}
