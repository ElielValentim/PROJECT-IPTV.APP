import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vnexus_tv/core/device/device_profile.dart';
import 'package:vnexus_tv/core/theme/app_colors.dart';
import 'package:vnexus_tv/core/theme/app_theme.dart';
import 'package:vnexus_tv/core/widgets/vn/vn.dart';
import 'package:vnexus_tv/data/local/preferences.dart';
import 'package:vnexus_tv/features/conteudo/providers.dart';
import 'package:vnexus_tv/features/listas/adicionar_lista_screen.dart';
import 'package:vnexus_tv/features/listas/listas_controller.dart';

import 'golden/golden_utils.dart';

/// APP-04: setas nos formulários que sobraram com o erro do login. A correção
/// vale só no Windows; o Android TV continua com a busca padrão.
class _Listas extends ListasController {
  @override
  EstadoListas build() => const EstadoListas(carregado: true, contaLida: true);
}

class _Parental extends ParentalController {
  _Parental(this.pin);
  final bool pin;
  @override
  EstadoParental build() => EstadoParental(temPin: pin);
}

void main() {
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

  Future<void> abrir(WidgetTester t, Widget tela, Size tam, {bool temPin = true}) async {
    await t.runAsync(carregarFontes);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = tam;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [
        isTvProvider.overrideWithValue(true),
        sharedPrefsProvider.overrideWithValue(prefs),
        listasProvider.overrideWith(_Listas.new),
        parentalProvider.overrideWith(() => _Parental(temPin)),
        uidContaProvider.overrideWithValue(() => 'conta'),
      ],
      child: MaterialApp.router(
        theme: construirTema(CorDestaque.magenta.cor),
        scrollBehavior: const VnRolagem(),
        builder: (_, c) => VnModo(tv: true, child: c!),
        routerConfig: GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => tela)]),
      ),
    ));
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> seta(WidgetTester t, LogicalKeyboardKey k, [int vezes = 1]) async {
    for (var i = 0; i < vezes; i++) {
      await t.sendKeyEvent(k);
      await t.pump(const Duration(milliseconds: 400));
    }
  }

  /// O foco está no controle que mostra [texto]?
  void noFoco(WidgetTester t, String texto) {
    final f = FocusManager.instance.primaryFocus!.rect;
    final r = t.getRect(find.text(texto).last);
    expect(f.inflate(1).contains(r.center), isTrue, reason: 'o foco devia estar em "$texto" e está em $f');
  }

  const baixo = LogicalKeyboardKey.arrowDown;
  const cima = LogicalKeyboardKey.arrowUp;
  const dir = LogicalKeyboardKey.arrowRight;
  const esq = LogicalKeyboardKey.arrowLeft;
  const guia = 'URL do guia (EPG) — opcional';

  void noCampoDoGuia(WidgetTester t) {
    final f = FocusManager.instance.primaryFocus!;
    expect(f.debugLabel, 'campo-externo');
    final r = t.getRect(find.text(guia));
    expect((f.rect.top - r.bottom).abs(), lessThan(12));
  }

  for (final tam in const [Size(960, 540), Size(1280, 720)]) {
    // Passos a partir da aba: no Windows o clique nela já leva o foco (APP-17).
    for (final (aba, passos) in [('Xtream Codes', 4), ('URL M3U', 3), ('Arquivo / Colar', 4)]) {
      testar('Adicionar lista, $aba, $tam', (t) async {
        await abrir(t, const AdicionarListaScreen(), tam);
        await t.tap(find.text(aba));
        await t.pump(const Duration(seconds: 1));
        await seta(t, baixo, passos);
        noCampoDoGuia(t);
        await seta(t, baixo);
        noFoco(t, 'Conectar lista');
        await seta(t, esq);
        noFoco(t, 'Conectar lista');
        await seta(t, dir);
        noFoco(t, 'Testar conexão');
        await seta(t, dir);
        noFoco(t, 'Testar conexão');
        await seta(t, esq);
        noFoco(t, 'Conectar lista');
        await seta(t, cima);
        noCampoDoGuia(t);
      });
    }
  }

  testar('Android TV: Adicionar lista continua igual', (t) async {
    await abrir(t, const AdicionarListaScreen(), const Size(1280, 720));
    await seta(t, baixo, 6);
    noFoco(t, 'Testar conexão');
  }, p: TargetPlatform.android);

  for (final (temPin, principal, campos) in [(true, 'Desbloquear', 1), (false, 'Salvar PIN', 2)]) {
    testar('Diálogo do PIN: $principal', (t) async {
      await abrir(
        t,
        Consumer(builder: (c, ref, _) => Center(child: TextButton(onPressed: () => pedirPin(c, ref), child: const Text('abrir')))),
        const Size(1280, 720),
        temPin: temPin,
      );
      await t.tap(find.text('abrir'));
      await t.pump(const Duration(seconds: 1));
      await seta(t, baixo, campos);
      noFoco(t, principal);
      await seta(t, dir);
      noFoco(t, principal);
      await seta(t, esq);
      noFoco(t, 'Cancelar');
      await seta(t, esq);
      noFoco(t, 'Cancelar');
    });
  }
}
