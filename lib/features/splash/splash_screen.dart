import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/comuns.dart';
import '../../data/supabase/acesso_controller.dart';
import '../listas/listas_controller.dart';

/// Splash: logo oficial + carregamento. Enquanto aparece, o app confere a
/// sessão, `config_app` (manutenção, versão mínima), o perfil e a mensalidade.
/// O roteador sai daqui sozinho quando a verificação termina.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Mantém os controladores vivos e iniciando.
    ref.watch(acessoProvider);
    ref.watch(listasProvider);
    return const Scaffold(
      body: FundoMarca(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LogoVnexus(altura: 160),
              SizedBox(height: 36),
              SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3)),
            ],
          ),
        ),
      ),
    );
  }
}
