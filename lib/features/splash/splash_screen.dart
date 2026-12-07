import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants.dart';
import '../../core/versao.dart';
import '../../core/widgets/vn/vn.dart';
import '../../data/local/preferences.dart';
import '../../data/supabase/acesso_controller.dart';
import '../listas/listas_controller.dart';

/// Splash (`.splash`): logo oficial com o `pop`, barra `ld` e a versão.
/// Enquanto aparece, o app confere a sessão, `config_app` (manutenção, versão
/// mínima), o perfil e a mensalidade. O roteador sai daqui sozinho quando a
/// verificação termina.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Mantém os controladores vivos e iniciando.
    ref.watch(acessoProvider);
    ref.watch(listasProvider);
    final reduzir = ref.watch(settingsProvider.select((s) => s.reduzirAnimacoes));
    return Scaffold(body: VnSplash(reduzirAnimacoes: reduzir));
  }
}

/// O visual da abertura, separado para os testes e a comparação com o protótipo.
class VnSplash extends StatelessWidget {
  const VnSplash({super.key, this.reduzirAnimacoes = false});

  /// Troca o desfoque do `pop` por só opacidade (TV Box fraca). Tempo e curva iguais.
  final bool reduzirAnimacoes;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      // `background:radial-gradient(60% 60% at 50% 45%,#2a0f3d,#08070f 70%)`
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -.1),
          radius: .6,
          colors: [Color(0xFF2A0F3D), Color(0xFF08070F)],
          stops: [0, .7],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, c) => Stack(
          children: [
            Center(
              child: SizedBox(
                // `.lg{width:520px;max-width:86%}`
                width: c.maxWidth * .86 < 520 ? c.maxWidth * .86 : 520,
                child: _LogoPop(reduzir: reduzirAnimacoes),
              ),
            ),
            // `.ld{bottom:90px;width:180px;height:4px}`
            const Positioned(left: 0, right: 0, bottom: 90, child: Center(child: VnBarraCarregando())),
            // `.ver{bottom:56px;font-size:11px;letter-spacing:.2em}`
            Positioned(
              left: 0,
              right: 0,
              bottom: 56,
              child: Text(
                '${AppConst.nomeApp} · v${AppVersao.versao}',
                textAlign: TextAlign.center,
                style: VnTipo.sora(11, cor: VnCor.mu, espacamento: 2.2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Estado do `pop` no instante [t] (0–1, já com a curva): opacidade, escala,
/// desfoque (px) e força do brilho rosa (0–1).
/// O navegador não mistura `blur()` com `drop-shadow()`: o filtro troca de uma
/// vez na metade do progresso (medido no Chrome: `blur(10px)` até 50%, depois o brilho).
({double opacidade, double escala, double desfoque, double brilho}) vnPop(double t) =>
    (opacidade: t, escala: .85 + .15 * t, desfoque: t < .5 ? 10 : 0, brilho: t < .5 ? 0 : 1);

/// `@keyframes pop{from{opacity:0;transform:scale(.85);filter:blur(10px)}
/// to{opacity:1;transform:none;filter:drop-shadow(0 0 40px rgba(255,61,200,.35))}}`,
/// 1,2 s `cubic-bezier(.2,.8,.2,1) both`.
class _LogoPop extends StatefulWidget {
  const _LogoPop({required this.reduzir});
  final bool reduzir;

  @override
  State<_LogoPop> createState() => _LogoPopState();
}

class _LogoPopState extends State<_LogoPop> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: VnAnim.splashPop)..forward();
  late final Animation<double> _c = CurvedAnimation(parent: _a, curve: VnAnim.curvaMarca);

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // `.lg{border-radius:30px}`. O logo é o arquivo oficial, só recortado nos cantos como no CSS.
    final logo = ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: Image.asset(AppConst.logo, fit: BoxFit.contain, semanticLabel: AppConst.nomeApp),
    );
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        child: logo,
        builder: (_, f) {
          final p = vnPop(_c.value);
          Widget w = DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                // drop-shadow(0 0 40px rgba(255,61,200,.35))
                BoxShadow(color: const Color(0xFFFF3DC8).withValues(alpha: .35 * p.brilho), blurRadius: 40),
              ],
            ),
            child: f,
          );
          if (!widget.reduzir && p.desfoque > 0) {
            w = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: p.desfoque, sigmaY: p.desfoque), child: w);
          }
          return Opacity(
            opacity: p.opacidade.clamp(0, 1),
            child: Transform.scale(scale: p.escala, child: w),
          );
        },
      ),
    );
  }
}
