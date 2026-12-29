import 'package:flutter/material.dart';

import '../tv/entrada_windows.dart';
import 'app_colors.dart';

/// Estilos de texto com fontes variáveis (Sora e Unbounded embutidas em assets).
class AppText {
  AppText._();

  static TextStyle sora(double size, {int peso = 400, Color? cor, double? altura}) =>
      TextStyle(
        fontFamily: 'Sora',
        fontSize: size,
        fontWeight: _peso(peso),
        fontVariations: [FontVariation('wght', peso.toDouble())],
        color: cor,
        height: altura,
      );

  static TextStyle unbounded(double size, {int peso = 600, Color? cor}) =>
      TextStyle(
        fontFamily: 'Unbounded',
        fontSize: size,
        fontWeight: _peso(peso),
        fontVariations: [FontVariation('wght', peso.toDouble())],
        color: cor,
        letterSpacing: -0.2,
      );

  static FontWeight _peso(int p) {
    final i = ((p / 100).round() - 1).clamp(0, 8);
    return FontWeight.values[i];
  }
}

extension PesoTexto on TextStyle {
  /// Ajusta o peso em fontes variáveis (fontWeight + eixo `wght`).
  TextStyle peso(int p) => copyWith(
    fontWeight: AppText._peso(p),
    fontVariations: [FontVariation('wght', p.toDouble())],
  );
}

ThemeData construirTema(Color destaque) {
  final esquema = ColorScheme.dark(
    surface: AppColors.bg,
    onSurface: AppColors.tx,
    primary: destaque,
    onPrimary: Colors.black,
    secondary: AppColors.violeta,
    onSecondary: Colors.white,
    tertiary: AppColors.ciano,
    error: AppColors.erro,
    surfaceContainerHighest: AppColors.bgElevado,
    outline: AppColors.line,
  );

  final textos = TextTheme(
    displayLarge: AppText.unbounded(44, peso: 700, cor: AppColors.tx),
    displayMedium: AppText.unbounded(36, peso: 700, cor: AppColors.tx),
    displaySmall: AppText.unbounded(30, peso: 600, cor: AppColors.tx),
    headlineLarge: AppText.unbounded(26, peso: 600, cor: AppColors.tx),
    headlineMedium: AppText.unbounded(22, peso: 600, cor: AppColors.tx),
    headlineSmall: AppText.unbounded(19, peso: 600, cor: AppColors.tx),
    titleLarge: AppText.sora(19, peso: 700, cor: AppColors.tx),
    titleMedium: AppText.sora(16, peso: 600, cor: AppColors.tx),
    titleSmall: AppText.sora(14, peso: 600, cor: AppColors.tx),
    bodyLarge: AppText.sora(16, cor: AppColors.tx),
    bodyMedium: AppText.sora(14, cor: AppColors.tx),
    bodySmall: AppText.sora(12, cor: AppColors.mu),
    labelLarge: AppText.sora(14, peso: 600, cor: AppColors.tx),
    labelMedium: AppText.sora(12, peso: 600, cor: AppColors.tx),
    labelSmall: AppText.sora(11, peso: 500, cor: AppColors.mu),
  );

  // `.input` do protótipo: cantos 13, fundo branco 6%, borda --line.
  final borda = OutlineInputBorder(
    borderRadius: BorderRadius.circular(13),
    borderSide: const BorderSide(color: AppColors.line),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: esquema,
    scaffoldBackgroundColor: AppColors.bg,
    canvasColor: AppColors.bg,
    fontFamily: 'Sora',
    textTheme: textos,
    focusColor: destaque.withValues(alpha: 0.22),
    // O protótipo não tem ondulação (ripple) nem brilho de toque.
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    splashColor: Colors.transparent,
    // Mouse em cima de linhas e itens do Material: só no Windows (APP-17).
    hoverColor: entradaWindows ? const Color(0x14FFFFFF) : Colors.transparent,
    // Troca de tela instantânea (o `go()` do protótipo só redesenha).
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: SemTransicao(),
        TargetPlatform.iOS: SemTransicao(),
        TargetPlatform.windows: SemTransicao(),
        TargetPlatform.linux: SemTransicao(),
        TargetPlatform.macOS: SemTransicao(),
        TargetPlatform.fuchsia: SemTransicao(),
      },
    ),
    dividerColor: AppColors.line,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.bg,
      foregroundColor: AppColors.tx,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: AppText.unbounded(18, peso: 600, cor: AppColors.tx),
    ),
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.bgElevado,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: AppText.unbounded(18, peso: 600, cor: AppColors.tx),
      contentTextStyle: AppText.sora(14, cor: AppColors.tx),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0x0FFFFFFF),
      labelStyle: AppText.sora(14, cor: AppColors.mu),
      hintStyle: AppText.sora(14, cor: AppColors.mu),
      border: borda,
      enabledBorder: borda,
      focusedBorder: borda.copyWith(
        borderSide: BorderSide(color: destaque, width: 2),
      ),
      errorBorder: borda.copyWith(
        borderSide: const BorderSide(color: AppColors.erro),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    // Botões no padrão do protótipo (.btn.pri / .btn): cantos 14, texto 14/600.
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        overlayColor: _sobreBotao,
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? AppColors.card : destaque,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? AppColors.mu : Colors.white,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? AppColors.mu : Colors.white,
        ),
        textStyle: WidgetStatePropertyAll(AppText.sora(14, peso: 600)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        side: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused)
              ? const BorderSide(color: Colors.white, width: 3)
              : BorderSide.none,
        ),
        elevation: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? 0 : (s.contains(WidgetState.focused) ? 12 : 6),
        ),
        shadowColor: WidgetStatePropertyAll(destaque.withValues(alpha: 0.45)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        overlayColor: _sobreBotao,
        foregroundColor: const WidgetStatePropertyAll(AppColors.tx),
        iconColor: const WidgetStatePropertyAll(AppColors.tx),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused)
              ? destaque.withValues(alpha: 0.22)
              : Colors.white.withValues(alpha: 0.10),
        ),
        textStyle: WidgetStatePropertyAll(AppText.sora(14, peso: 600)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        side: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused)
              ? BorderSide(color: destaque, width: 2.5)
              : const BorderSide(color: AppColors.line),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        overlayColor: _sobreBotao,
        foregroundColor: WidgetStatePropertyAll(destaque),
        textStyle: WidgetStatePropertyAll(AppText.sora(14, peso: 600)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused)
              ? destaque.withValues(alpha: 0.18)
              : Colors.transparent,
        ),
        side: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused)
              ? BorderSide(color: destaque, width: 2)
              : BorderSide.none,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        overlayColor: _sobreBotao,
        foregroundColor: const WidgetStatePropertyAll(AppColors.tx),
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused)
              ? destaque.withValues(alpha: 0.30)
              : Colors.transparent,
        ),
        side: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.focused)
              ? BorderSide(color: destaque, width: 2)
              : BorderSide.none,
        ),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: AppColors.mu,
      textColor: AppColors.tx,
      selectedColor: destaque,
      selectedTileColor: destaque.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    // `.tg` do protótipo: bolinha branca, trilho na cor de destaque quando ligado.
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? destaque : const Color(0x2EFFFFFF),
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      thumbIcon: const WidgetStatePropertyAll(null),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? destaque : Colors.transparent,
      ),
      checkColor: const WidgetStatePropertyAll(Colors.black),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: destaque,
      linearTrackColor: AppColors.line,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: destaque,
      thumbColor: destaque,
      inactiveTrackColor: AppColors.line,
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: AppColors.tx,
      unselectedLabelColor: AppColors.mu,
      indicatorColor: destaque,
      labelStyle: AppText.sora(14, peso: 700),
      unselectedLabelStyle: AppText.sora(14, peso: 500),
      dividerColor: AppColors.line,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.bgElevado,
      indicatorColor: destaque.withValues(alpha: 0.22),
      labelTextStyle: WidgetStatePropertyAll(AppText.sora(11, peso: 600)),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? destaque : AppColors.mu,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.bgElevado,
      contentTextStyle: AppText.sora(14, cor: AppColors.tx),
      behavior: SnackBarBehavior.floating,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.card,
      selectedColor: destaque.withValues(alpha: 0.25),
      labelStyle: AppText.sora(13, peso: 600, cor: AppColors.tx),
      side: const BorderSide(color: AppColors.line),
    ),
  );
}

/// Botões do Material com o mouse em cima, só no Windows (`null` = como sempre foi).
WidgetStateProperty<Color?>? get _sobreBotao => entradaWindows
    ? WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.hovered) ? const Color(0x2EFFFFFF) : null)
    : null;

/// Transição de página nenhuma (troca de tela instantânea, como no protótipo).
class SemTransicao extends PageTransitionsBuilder {
  const SemTransicao();

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => Duration.zero;

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget child) =>
      child;
}

/// Rolagem sem o efeito de borda do Android (stretch/glow): o protótipo não tem.
class VnRolagem extends MaterialScrollBehavior {
  const VnRolagem();

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) {
    if (!entradaWindows || axisDirectionToAxis(details.direction) != Axis.horizontal) return child;
    final lista = context is StatefulElement ? context.state : null;
    return lista is ScrollableState ? RodaHorizontal(lista: lista, child: child) : child;
  }
}
