import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/device/device_profile.dart';
import 'core/env.dart';
import 'core/theme/app_colors.dart';
import 'data/local/preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Erros inesperados vão para o log (sem dados sensíveis) e não derrubam o app.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (erro, pilha) {
    debugPrint('Erro não tratado: ${erro.runtimeType}');
    return true;
  };

  MediaKit.ensureInitialized();

  final prefs = await SharedPreferences.getInstance();
  final perfil = await DeviceProfile.detectar();

  if (Env.supabaseConfigurado) {
    try {
      await Supabase.initialize(
        url: Env.supabaseUrl,
        publishableKey: Env.supabaseAnonKey,
        debug: false,
      );
    } catch (e) {
      debugPrint('Falha ao iniciar o Supabase: ${e.runtimeType}');
    }
  }

  // TV sempre em paisagem; celular livre (o player força paisagem).
  if (perfil.isTv) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: AppColors.bgElevado,
      statusBarIconBrightness: Brightness.light,
    ),
  );

  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        deviceProfileProvider.overrideWithValue(perfil),
      ],
      child: const VnexusApp(),
    ),
  );
}
