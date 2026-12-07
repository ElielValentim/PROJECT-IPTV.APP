import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/device/device_profile.dart';
import 'core/theme/app_theme.dart';
import 'core/tv/garantir_foco.dart';
import 'data/local/preferences.dart';
import 'l10n/app_localizations.dart';
import 'router/app_router.dart';
import 'core/widgets/vn/vn.dart';

class VnexusApp extends ConsumerWidget {
  const VnexusApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final destaque = ref.watch(settingsProvider.select((s) => s.destaque));
    final isTv = ref.watch(isTvProvider);

    return MaterialApp.router(
      title: 'VNEXUS TV',
      debugShowCheckedModeBanner: false,
      theme: construirTema(destaque.cor),
      darkTheme: construirTema(destaque.cor),
      themeMode: ThemeMode.dark,
      scrollBehavior: const VnRolagem(),
      routerConfig: router,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR'), Locale('pt')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Na TV o OK do controle (select) também ativa botões e itens.
      shortcuts: isTv
          ? {
              ...WidgetsApp.defaultShortcuts,
              const SingleActivator(LogicalKeyboardKey.select):
                  const ActivateIntent(),
            }
          : null,
      builder: (context, child) {
        // Mantém o tamanho do texto sob controle em TVs com escala exagerada.
        final mq = MediaQuery.of(context);
        final escala = mq.textScaler.clamp(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.2,
        );
        return MediaQuery(
          data: mq.copyWith(textScaler: escala),
          child: VnModo(
            tv: isTv,
            child: GarantirFocoTv(
              ativo: isTv,
              mudancas: router.routerDelegate,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
    );
  }
}
