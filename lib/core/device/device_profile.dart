import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../versao.dart';

/// Informações do aparelho, detectadas uma vez na abertura do app.
class DeviceProfile {
  const DeviceProfile({
    required this.isTv,
    required this.plataforma,
    required this.modelo,
    required this.marca,
    required this.versaoApp,
  });

  /// `true` em Android TV, Fire TV e TV Box (navegação por controle remoto).
  final bool isTv;

  /// android_tv | celular | tv_box | fire_tv | windows | ios
  final String plataforma;
  final String modelo;
  final String marca;
  final String versaoApp;

  /// Sugestão de nome amigável para o aparelho ("TV da Sala", "Celular Samsung"...).
  String get nomeSugerido {
    final m = marca.isEmpty
        ? ''
        : '${marca[0].toUpperCase()}${marca.substring(1)}';
    switch (plataforma) {
      case 'android_tv':
      case 'fire_tv':
        return 'TV da Sala';
      case 'tv_box':
        return 'TV Box ${m.isEmpty ? '' : m}'.trim();
      case 'windows':
        return 'Computador';
      default:
        return 'Celular ${m.isEmpty ? modelo : m}'.trim();
    }
  }

  /// Menos de 2 GB de RAM (liga "Reduzir animações" por padrão).
  static bool aparelhoFraco = false;

  static Future<DeviceProfile> detectar() async {
    var versao = '1.0.0';
    try {
      final pkg = await PackageInfo.fromPlatform();
      versao = pkg.version;
      AppVersao.versao = pkg.version;
      AppVersao.build = pkg.buildNumber;
    } catch (_) {}

    if (kIsWeb) {
      return DeviceProfile(
        isTv: false,
        plataforma: 'celular',
        modelo: 'web',
        marca: '',
        versaoApp: versao,
      );
    }
    final info = DeviceInfoPlugin();
    try {
      if (Platform.isAndroid) {
        final a = await info.androidInfo;
        try {
          aparelhoFraco = a.isLowRamDevice || (a.physicalRamSize > 0 && a.physicalRamSize < 2048);
        } catch (_) {}
        return perfilAndroid(
          recursos: a.systemFeatures,
          fabricante: a.manufacturer,
          marca: a.brand,
          modelo: a.model,
          versaoApp: versao,
        );
      }
      if (Platform.isIOS) {
        final i = await info.iosInfo;
        return DeviceProfile(
          isTv: false,
          plataforma: 'ios',
          modelo: i.utsname.machine,
          marca: 'Apple',
          versaoApp: versao,
        );
      }
      if (Platform.isWindows) {
        final w = await info.windowsInfo;
        return DeviceProfile(
          isTv: false,
          plataforma: 'windows',
          modelo: w.computerName,
          marca: 'PC',
          versaoApp: versao,
        );
      }
    } catch (_) {}
    return DeviceProfile(
      isTv: false,
      plataforma: 'celular',
      modelo: 'desconhecido',
      marca: '',
      versaoApp: versao,
    );
  }

  /// Regras de detecção no Android (isoladas para teste).
  @visibleForTesting
  static DeviceProfile perfilAndroid({
    required List<String> recursos,
    required String fabricante,
    required String marca,
    required String modelo,
    required String versaoApp,
  }) {
    final leanback =
        recursos.contains('android.software.leanback') ||
        recursos.contains('android.software.leanback_only') ||
        recursos.contains('android.hardware.type.television');
    final fireTv =
        recursos.contains('amazon.hardware.fire_tv') ||
        (fabricante.toLowerCase() == 'amazon' && modelo.startsWith('AFT'));
    final semToque = !recursos.contains('android.hardware.touchscreen');

    String plataforma;
    if (fireTv) {
      plataforma = 'fire_tv';
    } else if (leanback) {
      plataforma = 'android_tv';
    } else if (semToque) {
      plataforma = 'tv_box';
    } else {
      plataforma = 'celular';
    }
    return DeviceProfile(
      isTv: fireTv || leanback || semToque,
      plataforma: plataforma,
      modelo: modelo,
      marca: marca,
      versaoApp: versaoApp,
    );
  }
}

/// Sobrescrito em `main.dart` com o perfil real.
final deviceProfileProvider = Provider<DeviceProfile>(
  (ref) => const DeviceProfile(
    isTv: false,
    plataforma: 'celular',
    modelo: 'teste',
    marca: '',
    versaoApp: '1.0.0',
  ),
);

/// Atalho: o aparelho é TV?
final isTvProvider = Provider<bool>(
  (ref) => ref.watch(deviceProfileProvider).isTv,
);
