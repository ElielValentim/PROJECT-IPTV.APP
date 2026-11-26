import 'package:flutter/services.dart';

/// Ajudantes para as teclas do controle remoto (D-pad, OK, Voltar, Menu, números).
class TvKeys {
  TvKeys._();

  static bool isOk(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.select ||
      k == LogicalKeyboardKey.enter ||
      k == LogicalKeyboardKey.numpadEnter ||
      k == LogicalKeyboardKey.gameButtonA;

  static bool isMenu(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.contextMenu ||
      k == LogicalKeyboardKey.f1 ||
      k == LogicalKeyboardKey.info;

  static bool isVoltar(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.goBack ||
      k == LogicalKeyboardKey.escape ||
      k == LogicalKeyboardKey.browserBack;

  static bool isPlayPause(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.mediaPlayPause ||
      k == LogicalKeyboardKey.mediaPlay ||
      k == LogicalKeyboardKey.mediaPause ||
      k == LogicalKeyboardKey.space;

  static bool isCanalMais(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.channelUp || k == LogicalKeyboardKey.pageUp;

  static bool isCanalMenos(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.channelDown || k == LogicalKeyboardKey.pageDown;

  static final Map<LogicalKeyboardKey, int> _digitos = {
    LogicalKeyboardKey.digit0: 0,
    LogicalKeyboardKey.digit1: 1,
    LogicalKeyboardKey.digit2: 2,
    LogicalKeyboardKey.digit3: 3,
    LogicalKeyboardKey.digit4: 4,
    LogicalKeyboardKey.digit5: 5,
    LogicalKeyboardKey.digit6: 6,
    LogicalKeyboardKey.digit7: 7,
    LogicalKeyboardKey.digit8: 8,
    LogicalKeyboardKey.digit9: 9,
    LogicalKeyboardKey.numpad0: 0,
    LogicalKeyboardKey.numpad1: 1,
    LogicalKeyboardKey.numpad2: 2,
    LogicalKeyboardKey.numpad3: 3,
    LogicalKeyboardKey.numpad4: 4,
    LogicalKeyboardKey.numpad5: 5,
    LogicalKeyboardKey.numpad6: 6,
    LogicalKeyboardKey.numpad7: 7,
    LogicalKeyboardKey.numpad8: 8,
    LogicalKeyboardKey.numpad9: 9,
  };

  /// Número digitado no controle, ou `null` se a tecla não for um dígito.
  static int? digito(LogicalKeyboardKey k) => _digitos[k];
}
