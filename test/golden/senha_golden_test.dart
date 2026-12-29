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
import 'package:vnexus_tv/features/auth/alterar_senha_screen.dart';
import 'package:vnexus_tv/features/auth/esqueci_senha_screen.dart';

import 'golden_utils.dart';

class _Acesso extends AcessoController {
  @override
  EstadoAcesso build() => const EstadoAcesso(decisao: DecisaoAcesso.liberado);
}

/// APP-22 (fora do protótipo): telas da senha.
void main() {
  for (final (nome, tv) in const [('mobile', false), ('tv', true), ('windows', true)]) {
    for (final (arquivo, tela) in const [
      ('19-esqueci-senha', EsqueciSenhaScreen(usuario: 'seu.usuario')),
      ('20-alterar-senha', AlterarSenhaScreen()),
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
