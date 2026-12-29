@Tags(['golden'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/data/local/preferences.dart';
import 'package:vnexus_tv/data/supabase/acesso_controller.dart';
import 'package:vnexus_tv/data/supabase/modelos_acesso.dart';
import 'package:vnexus_tv/features/acesso/telas_acesso.dart';
import 'package:vnexus_tv/features/configuracoes/configuracoes_screen.dart';

import 'golden_utils.dart';

class _Acesso extends AcessoController {
  @override
  EstadoAcesso build() => EstadoAcesso(
    decisao: DecisaoAcesso.vencido,
    info: InfoAcesso(
      autenticado: true,
      perfilEncontrado: true,
      servidorAgora: DateTime.utc(2027, 1, 5, 18),
      config: const AppConfig(),
      usuario: 'seu.usuario',
      planoNome: 'Teste grátis',
      testeAte: DateTime.utc(2027, 1, 5, 17, 30),
    ),
  );
}

/// APP-21 (fora do protótipo): fim do teste grátis e "Minha conta" em teste.
void main() {
  for (final (nome, tv) in const [('mobile', false), ('tv', true), ('windows', true)]) {
    for (final (arquivo, tela) in [
      ('21-teste-terminou', const VencidoScreen()),
      (
        '22-conta-em-teste',
        Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ContaView(
              usuario: 'seu.usuario',
              status: 'ATIVO',
              plano: 'Teste grátis',
              vencimento: '05/01/2027',
              venceTexto: 'termina em 3 dias',
              telasEmUso: 1,
              telas: 2,
              listas: 1,
              teste: 'Teste grátis até 05/01, 14:30',
              onRenovar: () {},
              onAlterarSenha: () {},
            ),
          ),
        ),
      ),
    ]) {
      testWidgets('$nome $arquivo', (t) async {
        debugDefaultTargetPlatformOverride = nome == 'windows' ? TargetPlatform.windows : TargetPlatform.android;
        try {
          await prepararTela(t, tv: tv);
          SharedPreferences.setMockInitialValues({});
          final prefs = await SharedPreferences.getInstance();
          await t.pumpWidget(ProviderScope(
            overrides: [
              isTvProvider.overrideWithValue(tv),
              sharedPrefsProvider.overrideWithValue(prefs),
              acessoProvider.overrideWith(_Acesso.new),
              whatsappSuporteProvider.overrideWithValue('5591986161990'),
            ],
            child: appDemo(tela, tv: tv),
          ));
          await assentar(t);
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('capturas/$nome-$arquivo.png'));
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }
  }
}
