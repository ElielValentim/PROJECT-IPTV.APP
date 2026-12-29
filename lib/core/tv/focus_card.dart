import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/vn_tokens.dart';
import '../widgets/vn/vn_base.dart';
import 'entrada_windows.dart';
import 'tv_keys.dart';

/// Item focável usado em todo o app: funciona com toque (celular) e com
/// D-pad (TV). Ao receber foco, aumenta levemente, ganha borda e brilho na
/// cor de destaque e rola a tela para ficar visível.
///
/// OK = [onTap]. Segurar OK ou apertar Menu = [onLongPress].
class FocusCard extends StatefulWidget {
  const FocusCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onFocusChange,
    this.focusNode,
    this.autofocus = false,
    this.raio = 14,
    this.escala = 1.0,
    this.alinhamentoRolagem = 0.5,
    this.selecionado = false,
    this.mostrarBorda = true,
    this.corFundoFoco,
    this.onKey,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onFocusChange;
  final FocusNode? focusNode;
  final bool autofocus;
  final double raio;
  final double escala;

  /// Posição desejada do item na área visível ao rolar (0 = início, 0.5 = centro).
  final double alinhamentoRolagem;
  final bool selecionado;
  final bool mostrarBorda;
  final Color? corFundoFoco;

  /// Tratamento extra de teclas (retorne `handled` para consumir).
  final KeyEventResult Function(KeyEvent evento)? onKey;

  @override
  State<FocusCard> createState() => _FocusCardState();
}

class _FocusCardState extends State<FocusCard> {
  bool _focado = false;
  bool _pressionando = false;
  bool _longoDisparado = false;
  FocusNode? _proprio;
  bool _clicou = false;

  /// Só o Windows precisa do nó (para focar no clique).
  FocusNode? get _no => widget.focusNode ?? (entradaWindows ? _proprio ??= FocusNode() : null);

  @override
  void dispose() {
    _proprio?.dispose();
    super.dispose();
  }

  void _clique() {
    if (entradaWindows) {
      _clicou = !_focado; // focar pelo mouse não rola a tela
      _no?.requestFocus();
    }
    widget.onTap!();
  }

  KeyEventResult _tratarTecla(FocusNode node, KeyEvent e) {
    final extra = widget.onKey?.call(e);
    if (extra == KeyEventResult.handled) return extra!;

    final k = e.logicalKey;
    if (TvKeys.isOk(k)) {
      if (e is KeyDownEvent) {
        _pressionando = true;
        _longoDisparado = false;
        return KeyEventResult.handled;
      }
      if (e is KeyRepeatEvent) {
        if (_pressionando && !_longoDisparado && widget.onLongPress != null) {
          _longoDisparado = true;
          widget.onLongPress!();
        }
        return KeyEventResult.handled;
      }
      if (e is KeyUpEvent) {
        final disparar = _pressionando && !_longoDisparado;
        _pressionando = false;
        if (disparar) widget.onTap?.call();
        return KeyEventResult.handled;
      }
    }
    if (e is KeyDownEvent && TvKeys.isMenu(k) && widget.onLongPress != null) {
      widget.onLongPress!();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _mudouFoco(bool focado) {
    final clicou = _clicou;
    _clicou = false;
    setState(() => _focado = focado);
    widget.onFocusChange?.call(focado);
    if (focado) {
      if (!clicou && FocusManager.instance.highlightMode == FocusHighlightMode.traditional) {
        Scrollable.ensureVisible(context, alignment: widget.alinhamentoRolagem, duration: VnAnim.foco, curve: VnAnim.curvaFoco);
      }
    } else {
      _pressionando = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final destaque = Theme.of(context).colorScheme.primary;
    final ativo = _focado || widget.selecionado;
    final tv = VnModo.ehTv(context);
    final anel = _focado && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Focus(
      focusNode: _no,
      autofocus: widget.autofocus,
      onFocusChange: _mudouFoco,
      onKeyEvent: _tratarTecla,
      child: SobreMouse(
        ativo: widget.onTap != null,
        construtor: (_, sobre) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap == null ? null : _clique,
        onLongPress: widget.onLongPress,
        // Foco do protótipo: anel + brilho, 0,18 s ease (sem escala, salvo pedido explícito).
        child: AnimatedScale(
          scale: anel && tv ? widget.escala : 1,
          duration: VnAnim.foco,
          curve: VnAnim.curvaFoco,
          child: VnAnelFoco(
            ativo: (anel || sobre) && widget.mostrarBorda,
            tv: tv && (anel || !sobre),
            raio: widget.raio,
            child: AnimatedContainer(
              duration: VnAnim.foco,
              curve: VnAnim.curvaFoco,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(widget.raio),
                color: _focado ? widget.corFundoFoco : null,
                border: widget.mostrarBorda && widget.selecionado && !_focado
                    ? Border.all(color: destaque.withValues(alpha: 0.5), width: 2)
                    : null,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(widget.raio),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: ativo ? Colors.white : null),
                  child: widget.child,
                ),
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}
