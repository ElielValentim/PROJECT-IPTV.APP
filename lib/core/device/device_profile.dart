import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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

  /// `true` em Android TV, Fire TV, TV Box (navegação por controle remoto) e
  /// Windows (layout da TV com teclado e mouse).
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
        // Fabricante e modelo do BIOS (registro), nunca o nome do computador.
        Map<Object?, Object?>? hw;
        try {
          hw = await _canalAparelho.invokeMapMethod<Object?, Object?>('modelo');
        } catch (_) {}
        return perfilWindows(
          fabricante: hw?['fabricante'] as String?,
          modelo: hw?['modelo'] as String?,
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

  /// Canal nativo do aparelho (no Windows: `windows/runner/flutter_window.cpp`).
  static const _canalAparelho = MethodChannel('br.com.vnexustv/aparelho');

  /// Textos que os fabricantes deixam no BIOS quando não preenchem o campo.
  static const _semValor = {
    'system manufacturer',
    'system product name',
    'to be filled by o.e.m.',
    'default string',
    'not applicable',
    'none',
    'o.e.m.',
    'oem',
  };

  static String? _limpo(String? v) {
    final t = v?.trim() ?? '';
    return t.isEmpty || _semValor.contains(t.toLowerCase()) ? null : t;
  }

  /// Windows: layout da TV (teclado e mouse), fabricante e modelo do BIOS.
  /// Sem os dois, fica "PC" / "Computador".
  @visibleForTesting
  static DeviceProfile perfilWindows({String? fabricante, String? modelo, required String versaoApp}) {
    final fab = _limpo(fabricante);
    final mod = _limpo(modelo);
    return DeviceProfile(
      isTv: true,
      plataforma: 'windows',
      modelo: mod ?? 'Computador',
      marca: fab ?? 'PC',
      versaoApp: versaoApp,
    );
  }

  /// Versão do Windows para as falhas de reprodução, ex.: `Win 11 25H2 (26300)`.
  /// Curta porque o painel corta `versao_android` em 20 caracteres. O registro
  /// diz "Windows 10" também no 11; o build decide.
  static String versaoWindows({required String produto, required String versaoExibida, required int build}) {
    var numero = RegExp(r'^Windows (\d+)').firstMatch(produto.trim())?.group(1) ?? '';
    if (numero == '10' && build >= 22000) numero = '11';
    final texto = ['Win', numero, versaoExibida.trim(), '($build)'].where((t) => t.isNotEmpty).join(' ');
    return texto.length <= 20 ? texto : texto.substring(0, 20);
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
