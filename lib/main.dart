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
import 'core/device/orientacao.dart';
import 'core/env.dart';
import 'core/theme/app_colors.dart';
import 'core/vn_binding.dart';
import 'data/local/preferencias_vod.dart';
import 'data/local/preferences.dart';
import 'data/rede/texto_utf8.dart';

Future<void> main() async {
  // Animações nunca encurtadas pelo "Remover animações" do sistema (DECISOES).
  VnBinding.ensureInitialized();
  debugPrint(linhaAnimacoesDoSistema());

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
  // Novos padrões de fábrica aplicados uma única vez depois da atualização.
  await migrarPreferencias(prefs);
  final perfil = await DeviceProfile.detectar();

  if (Env.supabaseConfigurado) {
    try {
      await Supabase.initialize(
        url: Env.supabaseUrl,
        publishableKey: Env.supabaseAnonKey,
        // Respostas sempre decodificadas em UTF-8, mesmo sem `charset`.
        httpClient: ClienteUtf8(),
        debug: false,
      );
    } catch (e) {
      debugPrint('Falha ao iniciar o Supabase: ${e.runtimeType}');
    }
  }

  // TV: paisagem. Celular: vertical (o player força paisagem). Tablet: livre.
  await Orientacao.iniciar(isTv: perfil.isTv);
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
