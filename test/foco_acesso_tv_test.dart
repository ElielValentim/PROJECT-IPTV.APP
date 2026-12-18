import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vnexus_tv/data/supabase/acesso_controller.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/core/tv/tv_text_field.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/features/auth/cadastro_screen.dart';
import 'package:vnexus_tv/features/auth/login_screen.dart';

import 'golden/golden_utils.dart';

/// Setas no login e no cadastro no Windows (modo TV com teclado), nos
/// tamanhos lógicos 960×540 e 1280×720. A correção (vizinhos explícitos) vale
/// só no Windows; o último grupo confere que no Android nada mudou.
/// Critérios do Eliel:
/// - do último campo, ↓ leva ao botão principal (Entrar / Criar conta);
/// - no segundo botão, → não volta para o campo de cima.
void main() {
  Future<void> abrir(WidgetTester t, Widget tela, Size tam) async {
    await t.runAsync(carregarFontes);
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic);
    t.view.devicePixelRatio = 1.0;
    t.view.physicalSize = tam;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [
        isTvProvider.overrideWithValue(true),
        whatsappSuporteProvider.overrideWithValue('5591986161990'),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: construirTema(CorDestaque.magenta.cor),
        scrollBehavior: const VnRolagem(),
        home: VnModo(tv: true, child: tela),
      ),
    ));
    await t.pump(const Duration(milliseconds: 50));
    await t.pump(const Duration(seconds: 1));
  }

  /// Roda o teste com a plataforma trocada e a devolve antes do fim do corpo.
  void testar(String nome, Future<void> Function(WidgetTester t) corpo, {TargetPlatform p = TargetPlatform.windows}) {
    testWidgets(nome, (t) async {
      debugDefaultTargetPlatformOverride = p;
      try {
        await corpo(t);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  Future<void> tecla(WidgetTester t, LogicalKeyboardKey k) async {
    await t.sendKeyEvent(k);
    await t.pump(const Duration(milliseconds: 400));
  }

  Rect? focado() => FocusManager.instance.primaryFocus?.rect;

  /// O foco está no botão com este texto?
  bool noBotao(WidgetTester t, String texto) {
    final f = focado();
    if (f == null) return false;
    final r = t.getRect(find.ancestor(of: find.text(texto), matching: find.byType(VnBotao)).first);
    return f.contains(r.center) && r.contains(f.center);
  }

  /// O foco está no campo com este rótulo?
  bool noCampo(WidgetTester t, String rotulo) {
    final f = focado();
    if (f == null) return false;
    final campo = find.ancestor(of: find.text(rotulo), matching: find.byType(TvTextField)).first;
    final r = t.getRect(find.descendant(of: campo, matching: find.byType(TextFormField)));
    return f.overlaps(r);
  }

  String onde(WidgetTester t, List<String> campos, List<String> botoes) {
    for (final b in botoes) {
      if (noBotao(t, b)) return 'botão "$b"';
    }
    for (final c in campos) {
      if (noCampo(t, c)) return 'campo "$c"';
    }
    return 'outro (${focado()})';
  }

  for (final tam in const [Size(960, 540), Size(1280, 720)]) {
    final nome = '${tam.width.toInt()}×${tam.height.toInt()}';

    group('Login $nome', () {
      const campos = ['Nome de usuário', 'Senha'];
      const botoes = ['Entrar', 'Criar conta'];

      testar('Senha ↓ leva a Entrar', (t) async {
        await abrir(t, const LoginScreen(), tam);
        expect(onde(t, campos, botoes), 'campo "Nome de usuário"');
        await tecla(t, LogicalKeyboardKey.arrowDown);
        expect(onde(t, campos, botoes), 'campo "Senha"');
        await tecla(t, LogicalKeyboardKey.arrowDown);
        expect(onde(t, campos, botoes), 'botão "Entrar"');
      });

      testar('Criar conta → não volta para a Senha; ← volta a Entrar', (t) async {
        await abrir(t, const LoginScreen(), tam);
        await tecla(t, LogicalKeyboardKey.arrowDown);
        await tecla(t, LogicalKeyboardKey.arrowDown);
        await tecla(t, LogicalKeyboardKey.arrowRight);
        expect(onde(t, campos, botoes), 'botão "Criar conta"');
        await tecla(t, LogicalKeyboardKey.arrowRight);
        expect(onde(t, campos, botoes), 'botão "Criar conta"');
        await tecla(t, LogicalKeyboardKey.arrowLeft);
        expect(onde(t, campos, botoes), 'botão "Entrar"');
        await tecla(t, LogicalKeyboardKey.arrowUp);
        expect(onde(t, campos, botoes), 'campo "Senha"');
      });
    });

    group('Cadastro $nome', () {
      const campos = ['Seu nome', 'Nome de usuário', 'WhatsApp (com DDD)', 'Senha', 'Confirme a senha'];
      const botoes = ['Criar conta', 'Já tenho conta'];

      Future<void> ateBotoes(WidgetTester t) async {
        for (var i = 0; i < 5; i++) {
          await tecla(t, LogicalKeyboardKey.arrowDown);
        }
      }

      testar('Confirme a senha ↓ leva a Criar conta', (t) async {
        await abrir(t, const CadastroScreen(), tam);
        expect(onde(t, campos, botoes), 'campo "Seu nome"');
        for (var i = 0; i < 4; i++) {
          await tecla(t, LogicalKeyboardKey.arrowDown);
        }
        expect(onde(t, campos, botoes), 'campo "Confirme a senha"');
        await tecla(t, LogicalKeyboardKey.arrowDown);
        expect(onde(t, campos, botoes), 'botão "Criar conta"');
      });

      testar('Já tenho conta → não volta para o campo de cima', (t) async {
        await abrir(t, const CadastroScreen(), tam);
        await ateBotoes(t);
        await tecla(t, LogicalKeyboardKey.arrowRight);
        expect(onde(t, campos, botoes), 'botão "Já tenho conta"');
        await tecla(t, LogicalKeyboardKey.arrowRight);
        expect(onde(t, campos, botoes), 'botão "Já tenho conta"');
        await tecla(t, LogicalKeyboardKey.arrowLeft);
        expect(onde(t, campos, botoes), 'botão "Criar conta"');
      });
    });
  }

  // A correção é só do Windows: no Android TV a busca padrão continua a mesma
  // de antes (Senha ↓ vai para "Criar conta", como na medição anterior).
  group('Android TV 1280×720 (sem mudança)', () {
    testar('Login: Senha ↓ continua na busca padrão', (t) async {
      await abrir(t, const LoginScreen(), const Size(1280, 720));
      await tecla(t, LogicalKeyboardKey.arrowDown);
      await tecla(t, LogicalKeyboardKey.arrowDown);
      expect(onde(t, const ['Nome de usuário', 'Senha'], const ['Entrar', 'Criar conta']), 'botão "Criar conta"');
      expect(find.byType(FocusTraversalGroup).evaluate().where((e) => (e.widget as FocusTraversalGroup).policy.runtimeType.toString() == '_Politica'), isEmpty);
    }, p: TargetPlatform.android);
  });
}
