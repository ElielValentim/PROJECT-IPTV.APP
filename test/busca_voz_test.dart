import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/features/busca/busca_screen.dart';

import 'golden/golden_utils.dart';

Widget _tela({required bool voz, bool ouvindo = false, bool tv = false, VoidCallback? onVoz}) => appDemo(
      Scaffold(body: BuscaView(tv: tv, controller: TextEditingController(), vozDisponivel: voz, ouvindo: ouvindo, onVoz: onVoz)),
      tv: tv,
    );

void main() {
  for (final tv in [false, true]) {
    final nome = tv ? 'TV' : 'celular';

    testWidgets('$nome: reconhecimento de voz indisponível → o microfone some', (t) async {
      await prepararTela(t, tv: tv);
      await t.pumpWidget(_tela(voz: false, tv: tv));
      expect(find.byIcon(Icons.mic_none_rounded), findsNothing);
      expect(find.byIcon(Icons.mic_rounded), findsNothing);
      expect(find.bySemanticsLabel('Buscar por voz'), findsNothing);
    });

    testWidgets('$nome: disponível → aparece e o toque chama a voz', (t) async {
      await prepararTela(t, tv: tv);
      var toques = 0;
      await t.pumpWidget(_tela(voz: true, tv: tv, onVoz: () => toques++));
      expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);
      await t.tap(find.byIcon(Icons.mic_none_rounded));
      expect(toques, 1);
    });

    testWidgets('$nome: ouvindo → ícone na cor de destaque, piscando', (t) async {
      await prepararTela(t, tv: tv);
      await t.pumpWidget(_tela(voz: true, ouvindo: true, tv: tv));
      expect(find.byIcon(Icons.mic_none_rounded), findsNothing);
      final icone = t.widget<Icon>(find.byIcon(Icons.mic_rounded));
      expect(icone.color, isNot(const Color(0xFFFFFFFF)));
      expect(find.ancestor(of: find.byIcon(Icons.mic_rounded), matching: find.byType(VnPulso)), findsOneWidget);
    });
  }
}
