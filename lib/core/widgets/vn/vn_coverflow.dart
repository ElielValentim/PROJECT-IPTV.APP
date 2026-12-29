import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, TileMode;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/vn_tokens.dart';
import '../../tv/entrada_windows.dart';
import '../../tv/tv_keys.dart';
import 'vn_animacoes.dart';
import 'vn_base.dart';

class VnDestaque {
  const VnDestaque({
    required this.id,
    required this.titulo,
    this.capa,
    this.rotulo,
    this.ano,
    this.genero,
    this.duracao,
    this.nota,
  });

  final String id;
  final String titulo;
  final String? capa;

  /// "FILME" / "SÉRIE".
  final String? rotulo;
  final int? ano;
  final String? genero;

  /// "2h 01" ou "3 temp.".
  final String? duracao;
  final double? nota;
}

/// Carrossel 3D (`coverflow()` / `rerenderCF()` do protótipo): item central em
/// destaque, laterais em perspectiva, rotação automática, deslizar no celular,
/// ←/→ na TV, pontinhos e título/chips do item central embaixo.
///
/// No máximo 7 cards montados. Estilo em [vnCfEstilo]. Com [reduzirAnimacoes]
/// (TV Box fraca) só sai o desfoque; o movimento é o mesmo.
class VnCoverflow extends StatefulWidget {
  const VnCoverflow({
    super.key,
    required this.itens,
    required this.onAbrir,
    this.tv = false,
    this.reduzirAnimacoes = false,
    this.autoplay = true,
    this.autofocus = false,
  });

  final List<VnDestaque> itens;
  final ValueChanged<VnDestaque> onAbrir;
  final bool tv;
  final bool reduzirAnimacoes;
  final bool autoplay;
  final bool autofocus;

  /// Largura (px) em que a capa é decodificada.
  static const larguraCapa = 400;

  @override
  State<VnCoverflow> createState() => _VnCoverflowState();
}

/// Estilo do carrossel. Decisão do Eliel (10/12/2026): [exemplo] (vídeo dele,
/// `docs/referencias/exemplo-carrossel-eliel.mp4`), **fora do protótipo**.
/// [prototipo] = `coverflow()` do protótipo (3D), mantido para voltar se ele pedir.
enum VnCfEstilo { prototipo, exemplo }

/// Estilo em uso (uma linha para trocar).
const VnCfEstilo vnCfEstilo = VnCfEstilo.exemplo;

/// Estado visual de um cartão para o deslocamento [o] (0 = centro).
class VnCfEstado {
  const VnCfEstado({
    required this.x,
    required this.z,
    required this.rot,
    required this.escala,
    required this.opacidade,
    required this.brilho,
    required this.desfoque,
  });

  /// `translateX`.
  final double x;

  /// `translateZ` (CSS).
  final double z;

  /// `rotateY` em graus (CSS).
  final double rot;

  final double escala;
  final double opacidade;

  /// `brightness()`.
  final double brilho;

  /// `blur(px)` do CSS = sigma do Flutter.
  final double desfoque;

  /// [largura] = largura do cartão (200). [passo] = passo do protótipo (118/170).
  factory VnCfEstado.para(int o, {required double passo, required double largura, VnCfEstilo estilo = vnCfEstilo}) {
    final a = o.abs();
    switch (estilo) {
      case VnCfEstilo.prototipo:
        // `translateX(o·passo) translateZ(−a·140) rotateY(−o·28deg) scale(a?.86:1)`,
        // `opacity:a>2?0:1−a·.18`, `brightness(1−a·.25)`.
        return VnCfEstado(
          x: o * passo,
          z: -a * 140,
          rot: -o * 28,
          escala: a == 0 ? 1 : .86,
          opacidade: a > 2 ? 0 : 1 - a * .18,
          brilho: 1 - a * .25,
          desfoque: 0,
        );
      case VnCfEstilo.exemplo:
        // Vídeo do Eliel: retos, laterais sobrepostas pela metade, menores,
        // mais escuras e desfocadas; a partir do 3º some.
        final b = math.min(a, 2);
        return VnCfEstado(
          x: o * largura * .5,
          z: 0,
          rot: 0,
          escala: 1 - b * .08,
          opacidade: a > 2 ? 0 : 1,
          brilho: 1 - b * .3,
          desfoque: b * 4.0,
        );
    }
  }

  /// Posição/escala com [tt] (`Cubic(.2,.8,.2,1)`, 0,55 s);
  /// opacidade, brilho e desfoque com [to] (`ease`, 0,5 s).
  static VnCfEstado lerp(VnCfEstado de, VnCfEstado para, double tt, double to) {
    double l(double a, double b, double t) => a + (b - a) * t;
    return VnCfEstado(
      x: l(de.x, para.x, tt),
      z: l(de.z, para.z, tt),
      rot: l(de.rot, para.rot, tt),
      escala: l(de.escala, para.escala, tt),
      opacidade: l(de.opacidade, para.opacidade, to),
      brilho: l(de.brilho, para.brilho, to),
      desfoque: l(de.desfoque, para.desfoque, to),
    );
  }

  /// `translateX translateZ rotateY scale` com `perspective:1100px`.
  /// No Flutter o eixo Z é invertido em relação ao CSS (+z afasta), e o
  /// `rotateY` também (por isso os sinais trocados).
  Matrix4 matriz() => Matrix4.identity()
    ..setEntry(3, 2, 1 / 1100)
    ..translateByDouble(x, 0, -z, 1)
    ..rotateY(-rot * math.pi / 180)
    ..scaleByDouble(escala, escala, 1, 1);
}

/// Deslocamento circular do cartão [k] em relação ao central [i] (`o>n/2 → o−=n`).
int vnCfDesloc(int k, int i, int n) {
  var o = k - i;
  if (o > n / 2) o -= n;
  if (o < -n / 2) o += n;
  return o;
}

class _VnCoverflowState extends State<VnCoverflow> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = vnControlador(this, duracao: VnAnim.coverflow);
  int _i = 0; // `S.cfI`
  List<VnCfEstado> _de = const [];
  List<VnCfEstado> _para = const [];
  Timer? _auto;
  bool _focado = false;
  bool _dedo = false; // `cf.matches(':hover')` no toque
  bool _mouse = false; // `cf.matches(':hover')` com o mouse (Windows)
  double? _x0;

  List<VnDestaque> get _itens => widget.itens.length > 7 ? widget.itens.sublist(0, 7) : widget.itens;
  int get _n => _itens.length;
  int get _atual => _n == 0 ? 0 : ((_i % _n) + _n) % _n;
  double get _passo => widget.tv ? VnTam.coverflowPassoTv : VnTam.coverflowPassoCel;

  List<VnCfEstado> _alvos() => [
        for (var k = 0; k < _n; k++)
          VnCfEstado.para(vnCfDesloc(k, _atual, _n), passo: _passo, largura: VnTam.coverflow.width),
      ];

  /// Estado de cada cartão agora (para recomeçar uma transição interrompida do ponto atual).
  List<VnCfEstado> _agora() {
    if (_de.length != _n || _para.length != _n) return _alvos();
    final ms = _anim.value * VnAnim.coverflow.inMilliseconds;
    final tt = VnAnim.curvaCoverflow.transform(_anim.value);
    final to = Curves.ease.transform((ms / VnAnim.coverflowOpacidade.inMilliseconds).clamp(0.0, 1.0));
    return [for (var k = 0; k < _n; k++) VnCfEstado.lerp(_de[k], _para[k], tt, to)];
  }

  @override
  void initState() {
    super.initState();
    _de = _para = _alvos();
    _anim.value = 1;
    if (widget.autoplay) {
      // `setInterval(()=>{if(cf.matches(':hover')||cf.contains(document.activeElement))return;S.cfI++;…},4500)`
      _auto = Timer.periodic(VnAnim.autoCoverflow, (_) {
        if (!mounted || _n < 2 || _focado || _dedo || _mouse) return;
        _ir(1);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _preCarregar();
  }

  @override
  void didUpdateWidget(VnCoverflow old) {
    super.didUpdateWidget(old);
    if (old.itens.length != widget.itens.length || old.tv != widget.tv) {
      _de = _para = _alvos();
      _anim.value = 1;
    }
    if (old.itens != widget.itens) _preCarregar();
  }

  /// Decodifica as capas dos 7 cartões já ao montar (mesmo provedor do [VnImagem]),
  /// para nenhuma troca esperar imagem.
  void _preCarregar() {
    for (final it in _itens) {
      final p = vnProvedorImagem(it.capa, VnCoverflow.larguraCapa);
      if (p != null) precacheImage(p, context, onError: (_, _) {});
    }
  }

  @override
  void dispose() {
    _auto?.cancel();
    _anim.dispose();
    super.dispose();
  }

  void _ir(int passos) {
    if (_n < 2) return;
    final atual = _agora();
    setState(() {
      _i += passos;
      _de = atual;
      _para = _alvos();
    });
    _anim.forward(from: 0);
  }

  /// Desfoque das laterais (vídeo do Eliel), por cima do RepaintBoundary do
  /// cartão: só o filtro muda por quadro. "Reduzir animações" tira o desfoque
  /// (e só ele: tempos, curva, posições, escala e brilho ficam iguais).
  /// O `ImageFiltered` fica sempre na árvore (só liga/desliga): entrar e sair
  /// dele recriaria o cartão e a imagem a cada troca.
  Widget _comDesfoque(Widget arte, double d) => ImageFiltered(
        enabled: d > .05 && !widget.reduzirAnimacoes,
        imageFilter: ImageFilter.blur(sigmaX: d, sigmaY: d, tileMode: TileMode.decal),
        child: arte,
      );

  void _irPara(int k) => _ir(vnCfDesloc(k, _atual, _n));

  KeyEventResult _tecla(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowLeft) {
      // TV: no primeiro cartão a seta vai para o menu lateral (PROMPT L, FocoRailTv).
      if (_atual == 0 && VnModo.ehTv(context)) return KeyEventResult.ignored;
      _ir(-1);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowRight) {
      _ir(1);
      return KeyEventResult.handled;
    }
    if (e is KeyDownEvent && TvKeys.isOk(k) && _n > 0) {
      widget.onAbrir(_itens[_atual]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    if (_n == 0) return const SizedBox.shrink();
    final acc = vnAcc(context);
    final card = VnTam.coverflow;
    final cur = _itens[_atual];
    final anelFoco = _focado && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

    // `z-index:10−a` muda na hora (não está na `transition`): ordena pelo destino.
    final ordem = List.generate(_n, (k) => k)
      ..sort((a, b) => vnCfDesloc(b, _atual, _n).abs().compareTo(vnCfDesloc(a, _atual, _n).abs()));

    // O cartão (arte + sombra) é montado uma vez por troca, fora do AnimatedBuilder:
    // a cada quadro só mudam a matriz, a opacidade e a camada do `brightness`, e o
    // desenho do cartão (RepaintBoundary) é reaproveitado.
    final cartoes = [
      for (var k = 0; k < _n; k++)
        SobreMouse(
          construtor: (_, sobre) => GestureDetector(
            onTap: () => k == _atual ? widget.onAbrir(_itens[k]) : _irPara(k),
            child: _CartaoCf(
              item: _itens[k],
              // `.cf .it` não anima o box-shadow: o foco troca a sombra na hora.
              foco: (k == _atual && anelFoco) || sobre ? acc : null,
            ),
          ),
        ),
    ];

    final palco = SizedBox(
      height: VnTam.coverflowAltura,
      child: LayoutBuilder(
        builder: (context, c) {
          final cx = c.maxWidth / 2;
          return AnimatedBuilder(
            animation: _anim,
            builder: (_, _) {
              final estados = _agora();
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  // Os 7 cartões ficam sempre montados (o invisível só não pinta nem
                  // recebe toque): entrar em cena não recria o cartão nem decodifica a capa.
                  for (final k in ordem)
                      // Chave por cartão: a ordem (z-index) muda a cada troca e,
                      // sem ela, cada posição passava a mostrar outro filme (imagem
                      // resolvida de novo, fade do CachedNetworkImage, tranco).
                      Positioned(
                        key: ValueKey<int>(k),
                        left: cx - card.width / 2,
                        top: 10,
                        width: card.width,
                        height: card.height,
                        child: IgnorePointer(
                          ignoring: estados[k].opacidade <= 0.001,
                          child: Opacity(
                          opacity: estados[k].opacidade.clamp(0.0, 1.0),
                          child: Transform(
                            alignment: Alignment.center,
                            transform: estados[k].matriz(),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                _comDesfoque(cartoes[k], estados[k].desfoque),
                                // `filter: brightness()`: camada preta por cima, fora do RepaintBoundary.
                                if (estados[k].brilho < .999)
                                  IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: (1 - estados[k].brilho).clamp(0.0, 1.0)),
                                        borderRadius: BorderRadius.circular(VnRaio.coverflow),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        ),
                      ),
                ],
              );
            },
          );
        },
      ),
    );

    return Focus(
      autofocus: widget.autofocus,
      canRequestFocus: widget.tv,
      onKeyEvent: _tecla,
      onFocusChange: (f) {
        setState(() => _focado = f);
        if (f && FocusManager.instance.highlightMode == FocusHighlightMode.traditional) {
          Scrollable.ensureVisible(context, alignment: .2, duration: VnAnim.foco, curve: VnAnim.curvaFoco);
        }
      },
      // `pointerdown`/`pointerup`: deslizar mais de 30 px troca o cartão.
      child: SobreMouse(
        ativo: false,
        aoMudar: (s) => _mouse = s,
        construtor: (_, _) => Listener(
        onPointerDown: (e) {
          _x0 = e.position.dx;
          _dedo = true;
        },
        onPointerUp: (e) {
          _dedo = false;
          final x0 = _x0;
          _x0 = null;
          if (x0 == null) return;
          final dx = e.position.dx - x0;
          if (dx.abs() > VnAnim.deslizeCoverflow) _ir(dx < 0 ? 1 : -1);
        },
        onPointerCancel: (_) {
          _dedo = false;
          _x0 = null;
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            palco,
            // .cf-nav
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var k = 0; k < _n; k++)
                    AnimatedContainer(
                      duration: VnAnim.pontos,
                      curve: Curves.ease,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: k == _atual ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: k == _atual ? acc : const Color(0x33FFFFFF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                ],
              ),
            ),
            // .cf-info
            Column(
              children: [
                // `.cf-info .y` existe sempre no protótipo: a linha fica reservada
                // mesmo sem ano, para a página não pular a cada troca.
                Text(cur.ano == null ? ' ' : '${cur.ano}', style: VnTipo.cfAno()),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: VnEsp.lateralCel),
                  child: Text(cur.titulo,
                      maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: VnTipo.cfTitulo()),
                ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (cur.genero != null) VnTag(cur.genero!),
                    if (cur.duracao != null) VnTag(cur.duracao!),
                    if (cur.nota != null && cur.nota! > 0) VnNota(cur.nota!),
                    // `.cf-info .meta` também existe sempre: sem dados, guarda a altura de uma etiqueta.
                    if (cur.genero == null && cur.duracao == null && (cur.nota == null || cur.nota! <= 0))
                      const Visibility(visible: false, maintainSize: true, maintainAnimation: true, maintainState: true, child: VnTag(' ')),
                  ],
                ),
              ],
            ),
          ],
        ),
        ),
      ),
    );
  }
}

/// Cartão do carrossel: arte, sombra e, no foco, o anel do CSS. A camada do
/// `brightness` fica fora (no palco), para o desenho daqui não mudar a cada quadro.
class _CartaoCf extends StatelessWidget {
  const _CartaoCf({required this.item, this.foco});
  final VnDestaque item;
  final Color? foco;

  @override
  Widget build(BuildContext context) {
    final cartao = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(VnRaio.coverflow),
        boxShadow: foco == null ? VnSombra.coverflow : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(VnRaio.coverflow),
        child: VnImagem(url: item.capa, nome: item.titulo, rotulo: item.rotulo, larguraCache: VnCoverflow.larguraCapa, tamanhoTitulo: 20),
      ),
    );
    return RepaintBoundary(
      child: foco == null ? cartao : CustomPaint(foregroundPainter: PintorAnelFoco(foco!, VnRaio.coverflow, 1), child: cartao),
    );
  }
}
