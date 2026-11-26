import 'dart:ui';

import 'package:flutter/services.dart';

/// Regras de orientação da tela.
///
/// - TV / TV Box / Fire Stick: sempre paisagem (o app não força nada além disso).
/// - Celular: vertical nas telas de navegação; o player força paisagem imersiva.
/// - Tablet: todas as orientações nas telas de navegação.
class Orientacao {
  Orientacao._();

  static bool _tv = false;

  /// Menor lado da tela ≥ 600 dp.
  static bool get ehTablet {
    final views = PlatformDispatcher.instance.views;
    if (views.isEmpty) return false;
    final v = views.first;
    final lado = v.physicalSize.shortestSide / v.devicePixelRatio;
    return lado >= 600;
  }

  static Future<void> iniciar({required bool isTv}) async {
    _tv = isTv;
    await navegacao();
  }

  /// Telas de navegação (e ao sair do player).
  static Future<void> navegacao() async {
    if (_tv) {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      return;
    }
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations(
      ehTablet
          ? DeviceOrientation.values
          : const [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown],
    );
  }

  /// Player: paisagem nos dois sentidos e tela cheia imersiva.
  static Future<void> player() async {
    if (_tv) return;
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }
}
