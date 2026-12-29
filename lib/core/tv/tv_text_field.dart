import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../device/device_profile.dart';
import 'entrada_windows.dart';
import 'tv_keys.dart';

/// Campo de texto que funciona bem no controle remoto.
///
/// Na TV, o D-pad passa pelo campo sem abrir o teclado. O teclado só abre
/// ao apertar OK. Ao confirmar (ou apertar Voltar), o foco volta para o campo
/// e a navegação pelas setas continua normalmente.
class TvTextField extends ConsumerStatefulWidget {
  const TvTextField({
    super.key,
    required this.controller,
    required this.rotulo,
    this.dica,
    this.senha = false,
    this.teclado,
    this.acao = TextInputAction.next,
    this.onSubmitted,
    this.onChanged,
    this.validador,
    this.icone,
    this.sufixo,
    this.autofocus = false,
    this.formatadores,
    this.capitalizacao = TextCapitalization.none,
    this.maxLinhas = 1,
    this.textoAjuda,
    this.erro,
    this.rotuloAcima = false,
  });

  final TextEditingController controller;
  final String rotulo;
  final String? dica;
  final bool senha;
  final TextInputType? teclado;
  final TextInputAction acao;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final FormFieldValidator<String>? validador;
  final IconData? icone;
  final Widget? sufixo;
  final bool autofocus;
  final List<TextInputFormatter>? formatadores;
  final TextCapitalization capitalizacao;
  final int maxLinhas;
  final String? textoAjuda;
  final String? erro;

  /// Rótulo em cima do campo (formulários do protótipo) em vez de dentro.
  final bool rotuloAcima;

  @override
  ConsumerState<TvTextField> createState() => _TvTextFieldState();
}

class _TvTextFieldState extends ConsumerState<TvTextField> {
  final _externo = FocusNode(debugLabel: 'campo-externo');
  late final FocusNode _interno = FocusNode(
    debugLabel: 'campo-interno',
    onKeyEvent: _teclaNoCampo,
  );
  bool _externoFocado = false;
  bool _ocultar = true;

  @override
  void initState() {
    super.initState();
    _interno.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _externo.dispose();
    _interno.dispose();
    super.dispose();
  }

  void _editar() {
    _interno.requestFocus();
    SystemChannels.textInput.invokeMethod('TextInput.show');
  }

  void _sairDaEdicao() {
    _externo.requestFocus();
  }

  /// Na TV, setas para cima/baixo e Voltar saem do modo de edição.
  KeyEventResult _teclaNoCampo(FocusNode node, KeyEvent e) {
    if (!ref.read(isTvProvider) || e is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final k = e.logicalKey;
    if (TvKeys.isVoltar(k) ||
        k == LogicalKeyboardKey.arrowDown ||
        k == LogicalKeyboardKey.arrowUp) {
      _sairDaEdicao();
      if (k == LogicalKeyboardKey.arrowDown) {
        _externo.focusInDirection(TraversalDirection.down);
      } else if (k == LogicalKeyboardKey.arrowUp) {
        _externo.focusInDirection(TraversalDirection.up);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final isTv = ref.watch(isTvProvider);
    final destaque = Theme.of(context).colorScheme.primary;

    final campo = TextFormField(
      controller: widget.controller,
      focusNode: _interno,
      autofocus: !isTv && widget.autofocus,
      obscureText: widget.senha && _ocultar,
      keyboardType: widget.teclado,
      textInputAction: widget.acao,
      inputFormatters: widget.formatadores,
      textCapitalization: widget.capitalizacao,
      maxLines: widget.senha ? 1 : widget.maxLinhas,
      autocorrect: false,
      enableSuggestions: !widget.senha,
      validator: widget.validador,
      onChanged: widget.onChanged,
      onFieldSubmitted: (v) {
        if (isTv) _sairDaEdicao();
        widget.onSubmitted?.call(v);
      },
      // Windows: clicar fora sai da edição, mas o foco fica no campo (as setas continuam).
      onTapOutside: isTv ? (entradaWindows ? (_) => _sairDaEdicao() : null) : (_) => _interno.unfocus(),
      decoration: InputDecoration(
        labelText: widget.rotuloAcima ? null : widget.rotulo,
        hintText: widget.dica,
        helperText: widget.textoAjuda,
        helperMaxLines: 2,
        errorText: widget.erro,
        prefixIcon: widget.icone == null ? null : Icon(widget.icone),
        suffixIcon:
            widget.sufixo ??
            (widget.senha
                ? ExcludeFocus(
                    excluding: isTv,
                    child: IconButton(
                      tooltip: _ocultar ? 'Mostrar senha' : 'Ocultar senha',
                      icon: Icon(
                        _ocultar ? Icons.visibility : Icons.visibility_off,
                      ),
                      onPressed: () => setState(() => _ocultar = !_ocultar),
                    ),
                  )
                : null),
        enabledBorder: _externoFocado
            ? OutlineInputBorder(
                borderRadius: BorderRadius.circular(13),
                borderSide: BorderSide(color: destaque, width: 2.5),
              )
            : null,
      ),
    );

    Widget comRotulo(Widget c) => !widget.rotuloAcima
        ? c
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.rotulo, style: TextStyle(fontFamily: 'Sora', fontSize: 12.5, color: Color(0xFF9D97B8))),
              const SizedBox(height: 6),
              c,
            ],
          );

    if (!isTv) return comRotulo(campo);

    // Na TV: um Focus externo recebe o D-pad; o campo interno fica fora da travessia.
    return comRotulo(Focus(
      focusNode: _externo,
      autofocus: widget.autofocus,
      onFocusChange: (f) {
        setState(() => _externoFocado = f);
        if (f) {
          Scrollable.ensureVisible(
            context,
            alignment: 0.4,
            duration: const Duration(milliseconds: 150),
          );
        }
      },
      onKeyEvent: (node, e) {
        // Windows, já digitando: o Enter é do campo (confirma), não abre a edição de novo.
        if (entradaWindows && _interno.hasFocus) return KeyEventResult.ignored;
        if (e is KeyDownEvent && TvKeys.isOk(e.logicalKey)) {
          _editar();
          return KeyEventResult.handled;
        }
        if (e is KeyDownEvent &&
            widget.senha &&
            TvKeys.isMenu(e.logicalKey)) {
          setState(() => _ocultar = !_ocultar);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: ExcludeFocusTraversal(child: campo),
    ));
  }
}
