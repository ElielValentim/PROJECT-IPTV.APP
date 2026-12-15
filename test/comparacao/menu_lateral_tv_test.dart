@Tags(['comparacao'])
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/core/tv/foco_rail.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/features/conteudo/vn_dados.dart';
import 'package:vnexus_tv/features/demo/dados_demo.dart';
import 'package:vnexus_tv/features/filmes/vod_screen.dart';
import 'package:vnexus_tv/features/inicio/inicio_screen.dart';

import '../golden/golden_utils.dart';

/// PROMPT L: quadros do caminho Início → menu → Filmes → volta ao conteúdo,
/// com o controle remoto, para o GIF de `docs/comparacao/menu_lateral_tv/`.
///
/// Gerar: `flutter test --run-skipped --tags comparacao --update-goldens test/comparacao/menu_lateral_tv_test.dart`
/// Depois: `python tool/comparacao_animacoes/montar_gif_menu_tv.py`
const _saida = '../../docs/comparacao/menu_lateral_tv/quadros';

const _nav = [
  VnItemNav('Busca', Icons.search_rounded),
  VnItemNav('Início', Icons.home_outlined, iconeAtivo: Icons.home_rounded),
  VnItemNav('TV ao vivo', Icons.live_tv_outlined, iconeAtivo: Icons.live_tv_rounded),
  VnItemNav('Guia', Icons.event_note_outlined),
  VnItemNav('Filmes', Icons.theaters_outlined, iconeAtivo: Icons.theaters_rounded),
  VnItemNav('Séries', Icons.video_library_outlined, iconeAtivo: Icons.video_library_rounded),
  VnItemNav('Minha lista', Icons.favorite_border_rounded, iconeAtivo: Icons.favorite_rounded),
  VnItemNav('Configurações', Icons.settings_outlined),
];

class _Shell extends StatefulWidget {
  const _Shell({required this.inicio, required this.filmes});
  final Widget inicio;
  final Widget filmes;
  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  int _aba = 1;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: VnCor.app,
    body: VnFundo(
      child: FocoRailTv(
        rail: VnRail(itens: _nav, selecionado: _aba, onSelecionar: (i) => setState(() => _aba = i), onPerfil: () {}),
        conteudo: FocusTraversalGroup(
          child: Navigator(
            key: ValueKey(_aba),
            onGenerateRoute: (_) => PageRouteBuilder<void>(pageBuilder: (_, _, _) => _aba == 4 ? widget.filmes : widget.inicio),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('menu lateral da TV com o controle', (t) async {
    final base = DateTime.utc(2026, 11, 26, 21, 30);
    await prepararTela(t, tv: true);
    final inicio = InicioView(
      dados: DadosInicio(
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
      ),
      tv: true,
      aba: 0,
      autoplay: false,
      agoraRef: base,
      onBuscar: () {},
      onPerfil: () {},
    );
    final cats = DadosDemo.categoriasFilmes;
    final filmes = VodView(
      titulo: 'Filmes',
      filme: true,
      tv: true,
      autoplay: false,
      categorias: [(catTodosVod, 'Todos'), ...cats.entries.map((e) => (e.key, e.value))],
      categoria: catTodosVod,
      itens: [for (final f in DadosDemo.filmes) ItemVod(f.extId, f.nome, f.capa, f.nota, f.ano, f.categoriaId)],
      favoritos: DadosDemo.favoritosFilmes,
      destaques: [for (final f in DadosDemo.filmes.take(7)) vnDestaqueFilme(f, categoria: cats[f.categoriaId])],
      onBuscar: () {},
      onPerfil: () {},
    );
    await t.pumpWidget(ProviderScope(
      overrides: [isTvProvider.overrideWithValue(true)],
      child: appDemo(_Shell(inicio: inicio, filmes: filmes), tv: true),
    ));
    await assentar(t);

    var n = 0;
    Future<void> quadro() async {
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('$_saida/${(n++).toString().padLeft(2, '0')}.png'));
    }

    Future<void> tecla(LogicalKeyboardKey k) async {
      await t.sendKeyEvent(k);
      await t.pump(const Duration(milliseconds: 90)); // meio do anel (0,18 s)
      await t.pump(const Duration(milliseconds: 200));
      await quadro();
    }

    await quadro(); // "Assistir" com foco
    await tecla(LogicalKeyboardKey.arrowLeft); // → item do menu na mesma altura (Guia)
    await tecla(LogicalKeyboardKey.arrowDown); // Filmes
    await t.sendKeyEvent(LogicalKeyboardKey.select); // OK abre Filmes
    await t.pump(const Duration(milliseconds: 50));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pump(const Duration(milliseconds: 500));
    await quadro();
    await tecla(LogicalKeyboardKey.arrowRight); // volta ao conteúdo (carrossel)
    await tecla(LogicalKeyboardKey.arrowLeft); // 1º cartão do carrossel → menu de novo
    await tecla(LogicalKeyboardKey.arrowRight); // volta ao mesmo item
  });
}
