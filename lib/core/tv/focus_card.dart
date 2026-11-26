import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
    this.escala = 1.06,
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
    setState(() => _focado = focado);
    widget.onFocusChange?.call(focado);
    if (focado) {
      Scrollable.ensureVisible(
        context,
        alignment: widget.alinhamentoRolagem,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    } else {
      _pressionando = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final destaque = Theme.of(context).colorScheme.primary;
    final ativo = _focado || widget.selecionado;
    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      onFocusChange: _mudouFoco,
      onKeyEvent: _tratarTecla,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _focado ? widget.escala : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.raio + 2),
              color: _focado ? widget.corFundoFoco : null,
              border: widget.mostrarBorda
                  ? Border.all(
                      color: _focado
                          ? destaque
                          : (widget.selecionado
                                ? destaque.withValues(alpha: 0.5)
                                : Colors.transparent),
                      width: 2.5,
                    )
                  : null,
              boxShadow: _focado
                  ? [
                      BoxShadow(
                        color: destaque.withValues(alpha: 0.45),
                        blurRadius: 22,
                        spreadRadius: 1,
                      ),
                    ]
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
    );
  }
}
