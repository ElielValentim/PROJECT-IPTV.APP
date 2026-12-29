import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/features/busca/busca_screen.dart';
import 'package:vnexus_tv/features/busca/escopo_busca.dart';
import 'package:vnexus_tv/features/demo/dados_demo.dart';

import 'golden/golden_utils.dart';

Widget _tela(EscopoBusca escopo, {ResultadoBusca? resultado, TextEditingController? ctrl, bool tv = false}) => appDemo(
      Scaffold(
        body: BuscaView(
          tv: tv,
          escopo: escopo,
          controller: ctrl ?? TextEditingController(),
          resultado: resultado,
          populares: const ['Ação'],
          aoVivo: escopo.incluiCanais ? DadosDemo.canais.take(2).toList() : const [],
        ),
      ),
      tv: tv,
    );

void main() {
  test('escopo vem da rota; desconhecido ou ausente é a busca geral', () {
    expect(EscopoBusca.de('filmes'), EscopoBusca.filmes);
    expect(EscopoBusca.de('series'), EscopoBusca.series);
    expect(EscopoBusca.de('canais'), EscopoBusca.canais);
    expect(EscopoBusca.de(null), EscopoBusca.geral);
    expect(EscopoBusca.de('xyz'), EscopoBusca.geral);
    expect(EscopoBusca.geral.rota, '/busca');
    expect(EscopoBusca.filmes.rota, '/busca?escopo=filmes');
  });

  test('cada escopo busca só o seu tipo', () {
    expect([EscopoBusca.geral.incluiCanais, EscopoBusca.geral.incluiFilmes, EscopoBusca.geral.incluiSeries], [true, true, true]);
    expect([EscopoBusca.filmes.incluiCanais, EscopoBusca.filmes.incluiFilmes, EscopoBusca.filmes.incluiSeries], [false, true, false]);
    expect([EscopoBusca.series.incluiCanais, EscopoBusca.series.incluiFilmes, EscopoBusca.series.incluiSeries], [false, false, true]);
    expect([EscopoBusca.canais.incluiCanais, EscopoBusca.canais.incluiFilmes, EscopoBusca.canais.incluiSeries], [true, false, false]);
  });

  testWidgets('texto do campo acompanha a aba (Início continua o do protótipo)', (t) async {
    for (final (e, dica) in [
      (EscopoBusca.geral, 'Canais, filmes, séries…'),
      (EscopoBusca.filmes, 'Buscar em Filmes'),
      (EscopoBusca.series, 'Buscar em Séries'),
      (EscopoBusca.canais, 'Buscar em Ao vivo'),
    ]) {
      await t.pumpWidget(_tela(e));
      expect(find.text(dica), findsOneWidget, reason: e.name);
    }
  });

  testWidgets('busca vazia em Filmes: sem "Ao vivo agora"; em Ao vivo e no Início, com', (t) async {
    await t.pumpWidget(_tela(EscopoBusca.filmes));
    expect(find.text('AO VIVO AGORA'), findsNothing);
    expect(find.text('Ação'), findsOneWidget);
    await t.pumpWidget(_tela(EscopoBusca.canais));
    expect(find.text('AO VIVO AGORA'), findsOneWidget);
    await t.pumpWidget(_tela(EscopoBusca.geral));
    expect(find.text('AO VIVO AGORA'), findsOneWidget);
  });

  testWidgets('busca filtrada mostra só o bloco do escopo', (t) async {
    await prepararTela(t, tv: false);
    final ctrl = TextEditingController(text: 'te');
    await t.pumpWidget(_tela(
      EscopoBusca.filmes,
      ctrl: ctrl,
      resultado: (canais: const [], filmes: DadosDemo.filmes.take(2).toList(), series: const []),
    ));
    expect(find.text('FILMES · 2'), findsOneWidget);
    expect(find.textContaining('CANAIS ·'), findsNothing);
    expect(find.textContaining('SÉRIES ·'), findsNothing);
  });
}
