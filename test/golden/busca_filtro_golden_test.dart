@Tags(['golden'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/data/busca/filtros_busca.dart';
import 'package:vnexus_tv/data/local/database.dart';
import 'package:vnexus_tv/features/busca/busca_screen.dart';
import 'package:vnexus_tv/features/busca/escopo_busca.dart';

import 'golden_utils.dart';

/// APP-19 (fora do protótipo): filtro ligado, com a grade e sem resultado.
void main() {
  final series = [
    for (var i = 0; i < 24; i++) SerieRow(id: i, listaId: 'L', extId: '$i', nome: 'Série fictícia ${i + 1}', nomeNorm: '', categoriaId: 'c', ordem: i),
  ];
  for (final (nome, tv, plataforma) in [('mobile', false, TargetPlatform.android), ('tv', true, TargetPlatform.android), ('windows', true, TargetPlatform.windows)]) {
    for (final vazio in [false, true]) {
      testWidgets('$nome — busca com filtro${vazio ? ', nada encontrado' : ''}', (t) async {
        debugDefaultTargetPlatformOverride = plataforma;
        try {
          await prepararTela(t, tv: tv);
          await t.pumpWidget(appDemo(
            comNavegacao(
              BuscaView(
                tv: tv,
                escopo: EscopoBusca.series,
                controller: TextEditingController(text: vazio ? 'trono' : ''),
                filtros: FiltroBusca.values,
                filtro: FiltroBusca.netflix,
                resultado: (canais: const [], filmes: const [], series: vazio ? const [] : series),
                grade: !vazio,
                totais: vazio ? const {} : const {2: 1284},
              ),
              tv: tv,
              aba: tv ? 5 : 3,
            ),
            tv: tv,
          ));
          await t.pump(const Duration(milliseconds: 600));
          expect(t.takeException(), isNull);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/$nome-17-busca-filtro${vazio ? '-vazio' : ''}.png'));
          await t.pumpWidget(const SizedBox());
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }
  }
}
