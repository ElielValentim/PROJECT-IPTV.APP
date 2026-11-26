import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/comuns.dart';
import '../../router/rotas.dart';

/// Splash: logo oficial + carregamento.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) context.go(Rotas.inicio);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: FundoMarca(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LogoVnexus(altura: 160),
            SizedBox(height: 36),
            SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
          ],
        ),
      ),
    ),
  );
}
