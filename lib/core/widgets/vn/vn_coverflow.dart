import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/vn_tokens.dart';
import '../../tv/tv_keys.dart';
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
/// No máximo 7 cards montados. Com [reduzirAnimacoes], troca o 3D por um
/// deslize simples (TV Box fraca).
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

  @override
  State<VnCoverflow> createState() => _VnCoverflowState();
}

class _VnCoverflowState extends State<VnCoverflow> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: VnAnim.coverflow);
  double _pos = 0; // posição contínua (índice)
  double _de = 0;
  double _para = 0;
  Timer? _auto;
  DateTime _ultimaInteracao = DateTime.fromMillisecondsSinceEpoch(0);
  bool _focado = false;
  double _arrasto = 0;

  List<VnDestaque> get _itens => widget.itens.length > 7 ? widget.itens.sublist(0, 7) : widget.itens;
  int get _n => _itens.length;
  int get _atual => _n == 0 ? 0 : ((_para.round() % _n) + _n) % _n;

  @override
  void initState() {
    super.initState();
    _anim.addListener(() {
      setState(() => _pos = _de + (_para - _de) * VnAnim.curvaCoverflow.transform(_anim.value));
    });
    if (widget.autoplay) {
      _auto = Timer.periodic(VnAnim.autoCoverflow, (_) {
        if (!mounted || _n < 2) return;
        if (DateTime.now().difference(_ultimaInteracao) < const Duration(seconds: 10)) return;
        _ir(1, automatico: true);
      });
    }
  }

  @override
  void dispose() {
    _auto?.cancel();
    _anim.dispose();
    super.dispose();
  }

  void _ir(int passos, {bool automatico = false}) {
    if (_n < 2) return;
    if (!automatico) _ultimaInteracao = DateTime.now();
    _de = _pos;
    _para = _para.roundToDouble() + passos;
    _anim.forward(from: 0);
  }

  void _irPara(int k) {
    var o = k - _atual;
    if (o > _n / 2) o -= _n;
    if (o < -_n / 2) o += _n;
    _ir(o);
  }

  KeyEventResult _tecla(FocusNode n, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.arrowLeft) {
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
    final passo = widget.tv ? VnTam.coverflowPassoTv : VnTam.coverflowPassoCel;
    final card = VnTam.coverflow;
    final cur = _itens[_atual];

    // Ordena do mais distante para o central (o central por cima).
    final ordem = List.generate(_n, (k) => k);
    double desloc(int k) {
      var o = k - _pos;
      o = o - (o / _n).roundToDouble() * _n; // volta ao intervalo (-n/2, n/2]
      return o;
    }

    ordem.sort((a, b) => desloc(b).abs().compareTo(desloc(a).abs()));

    final palco = SizedBox(
      height: VnTam.coverflowAltura,
      child: LayoutBuilder(
        builder: (context, c) {
          final cx = c.maxWidth / 2;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              for (final k in ordem)
                Builder(builder: (_) {
                  final o = desloc(k);
                  final a = o.abs();
                  if (a > 3) return const SizedBox.shrink();
                  final opac = a > 2 ? (1 - (a - 2)).clamp(0.0, 1.0) * (1 - 2 * .18) : (1 - a * .18);
                  final m = Matrix4.identity();
                  if (widget.reduzirAnimacoes) {
                    m.translateByDouble(o * passo * 1.75, 0, 0, 1);
                  } else {
                    m
                      ..setEntry(3, 2, 1 / 1100)
                      // CSS: translateZ(-a*140px) rotateY(-o*28deg). No Flutter o eixo Z
                      // da perspectiva é invertido: +z afasta.
                      ..translateByDouble(o * passo, 0, a * 140, 1)
                      ..rotateY(o * 28 * math.pi / 180);
                    final s = a < 1 ? 1 - .14 * a : .86;
                    m.scaleByDouble(s, s, 1, 1);
                  }
                  final central = a < .5;
                  return Positioned(
                    left: cx - card.width / 2,
                    top: 10,
                    width: card.width,
                    height: card.height,
                    child: Opacity(
                      opacity: opac.clamp(0.0, 1.0),
                      child: Transform(
                        alignment: Alignment.center,
                        transform: m,
                        child: GestureDetector(
                          onTap: () => central ? widget.onAbrir(_itens[k]) : _irPara(k),
                          child: RepaintBoundary(
                            child: AnimatedContainer(
                              duration: VnAnim.foco,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(VnRaio.coverflow),
                                boxShadow: central && _focado ? VnSombra.foco(acc) : VnSombra.coverflow,
                                border: central && _focado ? Border.all(color: acc, width: 3) : null,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(VnRaio.coverflow),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    VnImagem(
                                      url: _itens[k].capa,
                                      nome: _itens[k].titulo,
                                      rotulo: _itens[k].rotulo,
                                      larguraCache: 400,
                                      tamanhoTitulo: 20,
                                    ),
                                    // filter:brightness(1 - a*.25)
                                    if (a > 0.01) ColoredBox(color: Colors.black.withValues(alpha: (a * .25).clamp(0, .75))),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
            ],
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
        if (f) Scrollable.ensureVisible(context, alignment: .2, duration: VnAnim.foco);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => _arrasto = 0,
        onHorizontalDragUpdate: (d) => _arrasto += d.delta.dx,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (_arrasto < -40 || v < -300) {
            _ir(1);
          } else if (_arrasto > 40 || v > 300) {
            _ir(-1);
          }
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
                if (cur.ano != null) Text('${cur.ano}', style: VnTipo.cfAno()),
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
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
