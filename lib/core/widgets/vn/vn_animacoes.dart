import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/vn_tokens.dart';
import 'vn_base.dart';

/// Movimentos do protótipo que não são de um componente só
/// (keyframes `pulse`, `spin`, `ld`, `kb`, `sh`, `din`, `pop` e o `.toast`).

/// Controle de animação do app: **sempre** com [AnimationBehavior.preserve].
///
/// Com "Remover animações" (Acessibilidade), escala de animação desligada ou
/// alguns modos de economia, o Android liga `disableAnimations` e o Flutter
/// encurta todo controle `normal` para 5% do tempo (os 550 ms do carrossel
/// viravam um quadro). Quem reduz movimento é a opção "Reduzir animações" do
/// próprio app, que só tira desfoque e nunca muda tempos (DECISOES).
AnimationController vnControlador(TickerProvider vsync, {Duration? duracao, double valor = 0}) =>
    AnimationController(vsync: vsync, duration: duracao, value: valor, animationBehavior: AnimationBehavior.preserve);

// ---------------------------------------------------------------------------
// pulse — `@keyframes pulse{50%{opacity:.25}}` (curva `ease` em cada metade)
// ---------------------------------------------------------------------------

/// Valor do `pulse` no instante [t] (0–1 do ciclo): 1 → .25 → 1, `ease` por trecho.
double vnPulso(double t) {
  final u = t % 1;
  return u < .5 ? 1 - .75 * Curves.ease.transform(u / .5) : .25 + .75 * Curves.ease.transform((u - .5) / .5);
}

/// Pisca o filho com o `pulse` (`.live-dot::before` 1,2 s; `.s-box .caret` 1 s).
class VnPulso extends StatefulWidget {
  const VnPulso({super.key, required this.child, this.duracao = VnAnim.pulsoAoVivo});
  final Widget child;
  final Duration duracao;

  @override
  State<VnPulso> createState() => _VnPulsoState();
}

class _VnPulsoState extends State<VnPulso> with SingleTickerProviderStateMixin {
  late final AnimationController _a = vnControlador(this, duracao: widget.duracao)..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _a,
      child: widget.child,
      builder: (_, c) => Opacity(opacity: vnPulso(_a.value), child: c),
    ),
  );
}

// ---------------------------------------------------------------------------
// spin — `.p-load i` (56 px, borda 4, topo na cor de destaque, .9s linear)
// ---------------------------------------------------------------------------

/// Anel girando do protótipo (substitui o `CircularProgressIndicator`).
class VnGiro extends StatefulWidget {
  const VnGiro({super.key, this.tamanho = 56, this.espessura = 4});
  final double tamanho;
  final double espessura;

  @override
  State<VnGiro> createState() => _VnGiroState();
}

class _VnGiroState extends State<VnGiro> with SingleTickerProviderStateMixin {
  late final AnimationController _a = vnControlador(this, duracao: VnAnim.giro)..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final acc = vnAcc(context);
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.tamanho,
        child: RotationTransition(
          turns: _a,
          child: CustomPaint(painter: _PintorGiro(acc, widget.espessura)),
        ),
      ),
    );
  }
}

class _PintorGiro extends CustomPainter {
  _PintorGiro(this.acc, this.esp);
  final Color acc;
  final double esp;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(esp / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = esp;
    canvas.drawArc(r, 0, math.pi * 2, false, p..color = const Color(0x26FFFFFF)); // rgba(255,255,255,.15)
    // `border-top-color`: o quarto de cima (de -135° a -45°).
    canvas.drawArc(r, -math.pi * .75, math.pi / 2, false, p..color = acc);
  }

  @override
  bool shouldRepaint(covariant _PintorGiro old) => old.acc != acc || old.esp != esp;
}

/// Carregando com o anel do protótipo e texto opcional.
class VnCarregando extends StatelessWidget {
  const VnCarregando({super.key, this.texto, this.tamanho = 40});
  final String? texto;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        VnGiro(tamanho: tamanho, espessura: tamanho >= 48 ? 4 : 3),
        if (texto != null) ...[
          const SizedBox(height: 14),
          Text(texto!, textAlign: TextAlign.center, style: VnTipo.sora(13.5, cor: VnCor.mu)),
        ],
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// ld — barra da abertura (`.splash .ld`: 180×4, faixa de 40%, 1,1 s ease-in-out)
// ---------------------------------------------------------------------------

/// Posição da faixa (em larguras dela) no instante [t]: −110% → 260%.
double vnBarraLd(double t) => -1.1 + 3.7 * Curves.easeInOut.transform(t % 1);

class VnBarraCarregando extends StatefulWidget {
  const VnBarraCarregando({super.key, this.largura = 180, this.altura = 4});
  final double largura;
  final double altura;

  @override
  State<VnBarraCarregando> createState() => _VnBarraCarregandoState();
}

class _VnBarraCarregandoState extends State<VnBarraCarregando> with SingleTickerProviderStateMixin {
  late final AnimationController _a = vnControlador(this, duracao: VnAnim.splashBarra)..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final faixa = widget.largura * .4;
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Container(
          width: widget.largura,
          height: widget.altura,
          color: const Color(0x1CFFFFFF), // #ffffff1c
          alignment: Alignment.centerLeft,
          child: AnimatedBuilder(
            animation: _a,
            builder: (_, c) => Transform.translate(offset: Offset(vnBarraLd(_a.value) * faixa, 0), child: c),
            child: Container(
              width: faixa,
              height: widget.altura,
              decoration: BoxDecoration(gradient: VnCor.brand, borderRadius: BorderRadius.circular(4)),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// tv-bar — barras de progresso que crescem (`transition:width .3s`)
// ---------------------------------------------------------------------------

/// `.tv-bar` / `.pbar`: barra cuja largura anima em 0,3 s ease.
class VnBarraProgresso extends StatelessWidget {
  const VnBarraProgresso({super.key, required this.valor, this.altura = 4, this.fundo = const Color(0x33FFFFFF)});

  /// 0–1. `null` = indeterminado (usa a faixa `ld`).
  final double? valor;
  final double altura;
  final Color fundo;

  @override
  Widget build(BuildContext context) {
    final v = valor;
    if (v == null) {
      return LayoutBuilder(builder: (_, c) => VnBarraCarregando(largura: c.maxWidth.isFinite ? c.maxWidth : 180, altura: altura));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(altura),
      child: Container(
        height: altura,
        color: fundo,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: v.clamp(0, 1)),
          duration: VnAnim.barraTv,
          curve: Curves.ease,
          builder: (_, x, _) => FractionallySizedBox(
            widthFactor: x,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(color: vnAcc(context), borderRadius: BorderRadius.circular(altura)),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// kb + sh — vídeo simulado (`.fakevid .art` Ken Burns 18 s; `.fakevid .shine` 7 s)
// ---------------------------------------------------------------------------

/// `kb`: escala 1 → 1,14 e deslocamento (0,0) → (−3%, 2%), ease-in-out, vai e volta.
Matrix4 vnKenBurns(double t, Size s) {
  final k = Curves.easeInOut.transform(t);
  final esc = 1 + .14 * k;
  // CSS: `scale(e) translate(x,y)` → translate em px da própria caixa, depois da escala.
  return Matrix4.identity()
    ..translateByDouble(s.width / 2, s.height / 2, 0, 1)
    ..scaleByDouble(esc, esc, 1, 1)
    ..translateByDouble(-s.width / 2 - .03 * k * s.width, -s.height / 2 + .02 * k * s.height, 0, 1);
}

/// `sh`: (−10%, −5%) → (40%, 20%), ease-in-out, vai e volta.
Offset vnBrilho(double t, Size s) {
  final k = Curves.easeInOut.transform(t);
  return Offset((-.10 + .50 * k) * s.width, (-.05 + .25 * k) * s.height);
}

/// Fundo "vídeo" do protótipo: a arte com Ken Burns (`inset:-8%`) e a faixa de luz.
class VnVideoFalso extends StatefulWidget {
  const VnVideoFalso({super.key, required this.child, this.ativo = true});

  /// A arte/capa.
  final Widget child;

  /// `animation-play-state`: para com o vídeo pausado.
  final bool ativo;

  @override
  State<VnVideoFalso> createState() => _VnVideoFalsoState();
}

class _VnVideoFalsoState extends State<VnVideoFalso> with TickerProviderStateMixin {
  late final AnimationController _kb = vnControlador(this, duracao: VnAnim.kenBurns);
  late final AnimationController _sh = vnControlador(this, duracao: VnAnim.brilho);

  @override
  void initState() {
    super.initState();
    _rodar();
  }

  @override
  void didUpdateWidget(VnVideoFalso old) {
    super.didUpdateWidget(old);
    if (old.ativo != widget.ativo) _rodar();
  }

  void _rodar() {
    if (widget.ativo) {
      _kb.repeat(reverse: true);
      _sh.repeat(reverse: true);
    } else {
      _kb.stop();
      _sh.stop();
    }
  }

  @override
  void dispose() {
    _kb.dispose();
    _sh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ClipRect(
      child: LayoutBuilder(
        builder: (_, c) {
          final caixa = Size(c.maxWidth, c.maxHeight);
          // `inset:-8%`: a arte é 16% maior que a moldura.
          final arte = Size(caixa.width * 1.16, caixa.height * 1.16);
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: -caixa.width * .08,
                top: -caixa.height * .08,
                width: arte.width,
                height: arte.height,
                child: AnimatedBuilder(
                  animation: _kb,
                  child: widget.child,
                  builder: (_, f) => Transform(transform: vnKenBurns(_kb.value, arte), child: f),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _sh,
                    builder: (_, _) => Transform.translate(
                      offset: vnBrilho(_sh.value, caixa),
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment(-.4, -.2), // at 30% 40%
                            radius: .5,
                            colors: [Color(0x2EFFFFFF), Color(0x00FFFFFF)], // rgba(255,255,255,.18) → transparent 70%
                            stops: [0, .7],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// din — entra da direita (`from{transform:translateX(40px);opacity:0}`)
// ---------------------------------------------------------------------------

class VnEntradaDireita extends StatefulWidget {
  const VnEntradaDireita({super.key, required this.child, required this.duracao});
  final Widget child;
  final Duration duracao;

  @override
  State<VnEntradaDireita> createState() => _VnEntradaDireitaState();
}

class _VnEntradaDireitaState extends State<VnEntradaDireita> with SingleTickerProviderStateMixin {
  late final AnimationController _a = vnControlador(this, duracao: widget.duracao)..forward();
  late final Animation<double> _c = CurvedAnimation(parent: _a, curve: Curves.ease);

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (_, f) => Opacity(
      opacity: _c.value,
      child: Transform.translate(offset: Offset(VnAnim.dinDeslocamento * (1 - _c.value), 0), child: f),
    ),
  );
}

// ---------------------------------------------------------------------------
// pop — `.p-rip{animation:pop .3s}` (opacidade 0→1, escala .85→1; o desfoque só na abertura)
// ---------------------------------------------------------------------------

class VnPop extends StatefulWidget {
  const VnPop({super.key, required this.child, this.duracao = VnAnim.ripple, this.curva = Curves.ease});
  final Widget child;
  final Duration duracao;
  final Curve curva;

  @override
  State<VnPop> createState() => _VnPopState();
}

class _VnPopState extends State<VnPop> with SingleTickerProviderStateMixin {
  late final AnimationController _a = vnControlador(this, duracao: widget.duracao)..forward();
  late final Animation<double> _c = CurvedAnimation(parent: _a, curve: widget.curva);

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (_, f) => Opacity(
      opacity: _c.value.clamp(0, 1),
      child: Transform.scale(scale: .85 + .15 * _c.value, child: f),
    ),
  );
}

// ---------------------------------------------------------------------------
// toast — `.toast` (branco, sobe 20 px com fade .3s, fica 2 s)
// ---------------------------------------------------------------------------

/// Aviso do protótipo. Substitui o `SnackBar` do Material.
class VnToast {
  VnToast._();

  static OverlayEntry? _atual;
  static _ToastHandle? _handle;

  /// Mostra [texto] por 1,9 s (+ 0,3 s saindo), como o `toast()` do protótipo.
  static void mostrar(BuildContext context, String texto) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    mostrarEm(overlay, texto, tv: VnModo.ehTv(context));
  }

  /// Mesmo aviso, direto num [overlay] (avisos que não nascem de uma tela).
  static void mostrarEm(OverlayState overlay, String texto, {required bool tv}) {
    final handle = _handle;
    if (handle != null && _atual != null) {
      // Igual ao protótipo: troca o texto e reinicia o tempo, sem nova entrada.
      handle.trocar(texto);
      return;
    }
    late final OverlayEntry entrada;
    final h = _ToastHandle();
    entrada = OverlayEntry(
      builder: (_) => _ToastView(
        texto: texto,
        handle: h,
        fundo: tv ? 30 : 100, // `.app.mobile .toast{bottom:100px}`
        aoSumir: () {
          entrada.remove();
          if (identical(_atual, entrada)) {
            _atual = null;
            _handle = null;
          }
        },
      ),
    );
    _atual = entrada;
    _handle = h;
    overlay.insert(entrada);
  }
}

class _ToastHandle {
  void Function(String)? _trocar;
  void trocar(String t) => _trocar?.call(t);
}

class _ToastView extends StatefulWidget {
  const _ToastView({required this.texto, required this.handle, required this.fundo, required this.aoSumir});
  final String texto;
  final _ToastHandle handle;
  final double fundo;
  final VoidCallback aoSumir;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView> {
  late String _texto = widget.texto;
  bool _visivel = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    widget.handle._trocar = (t) {
      setState(() {
        _texto = t;
        _visivel = true;
      });
      _agendar();
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _visivel = true);
    });
    _agendar();
  }

  void _agendar() {
    _t?.cancel();
    _t = Timer(VnAnim.toastNaTela, () {
      if (!mounted) return;
      setState(() => _visivel = false);
      _t = Timer(VnAnim.toast, widget.aoSumir);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    bottom: widget.fundo,
    child: IgnorePointer(
      child: Center(
        child: VnToastCaixa(texto: _texto, visivel: _visivel),
      ),
    ),
  );
}

/// A caixa do toast com a transição (`translateY(20px)`→0 e opacidade, .3s ease).
class VnToastCaixa extends StatelessWidget {
  const VnToastCaixa({super.key, required this.texto, required this.visivel});
  final String texto;
  final bool visivel;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: visivel ? 1 : 0),
    duration: VnAnim.toast,
    curve: Curves.ease,
    builder: (_, t, c) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 20 * (1 - t)), child: c),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: Text(texto, maxLines: 1, style: VnTipo.sora(13, peso: 600, cor: const Color(0xFF0B0914))),
      ),
    ),
  );
}
