import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Teclado e mouse do computador (APP-17). Tudo aqui vale **só no Windows**: no
/// Android (celular, TV, TV Box e Fire TV) a árvore de widgets fica igual.
bool get entradaWindows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

/// Diz ao [construtor] se o cursor está em cima. Fora do Windows, sempre `false`
/// e nenhum widget a mais.
class SobreMouse extends StatefulWidget {
  const SobreMouse({super.key, required this.construtor, this.aoMudar, this.ativo = true});

  final Widget Function(BuildContext context, bool sobre) construtor;
  final ValueChanged<bool>? aoMudar;

  /// `false` = item sem ação: não muda o cursor nem destaca.
  final bool ativo;

  @override
  State<SobreMouse> createState() => _SobreMouseState();
}

class _SobreMouseState extends State<SobreMouse> {
  bool _sobre = false;

  void _mudou(bool v) {
    if (_sobre == v) return;
    setState(() => _sobre = v);
    widget.aoMudar?.call(v);
  }

  @override
  Widget build(BuildContext context) {
    if (!entradaWindows) return widget.construtor(context, false);
    return MouseRegion(
      cursor: widget.ativo ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => _mudou(true),
      onExit: (_) => _mudou(false),
      child: widget.construtor(context, _sobre && widget.ativo),
    );
  }
}

/// Roda do mouse em lista horizontal que não está dentro de uma página que rola:
/// a roda comum anda na própria lista. Dentro de uma página, a roda rola a página
/// (e Shift + roda anda na fileira, padrão do Flutter).
class RodaHorizontal extends StatelessWidget {
  const RodaHorizontal({super.key, required this.lista, required this.child});

  final ScrollableState lista;
  final Widget child;

  bool get _paginaRola {
    var s = lista.context.findAncestorStateOfType<ScrollableState>();
    while (s != null) {
      final p = s.position;
      if (axisDirectionToAxis(s.axisDirection) == Axis.vertical && p.hasContentDimensions && p.maxScrollExtent > p.minScrollExtent) {
        return true;
      }
      s = s.context.findAncestorStateOfType<ScrollableState>();
    }
    return false;
  }

  void _sinal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent || e.scrollDelta.dy == 0 || HardwareKeyboard.instance.isShiftPressed) return;
    final p = lista.position;
    if (!p.hasContentDimensions || p.maxScrollExtent <= p.minScrollExtent || _paginaRola) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (_) => p.pointerScroll(e.scrollDelta.dy));
  }

  @override
  Widget build(BuildContext context) => Listener(onPointerSignal: _sinal, child: child);
}

/// Roda lateral, ou Shift + roda, para quem desenha a própria faixa (guia).
/// Fora do Windows devolve só o [child].
class RodaLateral extends StatelessWidget {
  const RodaLateral({super.key, required this.aoAndar, required this.child});

  final ValueChanged<double> aoAndar;
  final Widget child;

  void _sinal(PointerSignalEvent e) {
    if (e is! PointerScrollEvent) return;
    final dx = HardwareKeyboard.instance.isShiftPressed ? e.scrollDelta.dy + e.scrollDelta.dx : e.scrollDelta.dx;
    if (dx == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (_) => aoAndar(dx));
  }

  @override
  Widget build(BuildContext context) => entradaWindows ? Listener(onPointerSignal: _sinal, child: child) : child;
}
