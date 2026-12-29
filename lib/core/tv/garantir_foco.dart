import 'dart:async';

import 'package:flutter/widgets.dart';

import '../widgets/vn/vn_estrutura.dart' show NoLupa;

/// Na TV, garante que sempre exista um item focado depois de trocar de tela.
/// Sem isso, se nenhuma tela pedir foco, as setas do controle não fariam nada.
class GarantirFocoTv extends StatefulWidget {
  const GarantirFocoTv({super.key, required this.ativo, required this.mudancas, required this.child});

  final bool ativo;

  /// Notifica a cada troca de rota.
  final Listenable mudancas;
  final Widget child;

  @override
  State<GarantirFocoTv> createState() => _GarantirFocoTvState();
}

class _GarantirFocoTvState extends State<GarantirFocoTv> {
  Timer? _t;
  int _esperas = 0;

  @override
  void initState() {
    super.initState();
    widget.mudancas.addListener(_agendar);
    _agendar();
  }

  @override
  void didUpdateWidget(covariant GarantirFocoTv old) {
    super.didUpdateWidget(old);
    if (old.mudancas != widget.mudancas) {
      old.mudancas.removeListener(_agendar);
      widget.mudancas.addListener(_agendar);
    }
  }

  void _agendar() {
    if (!widget.ativo) return;
    _t?.cancel();
    _esperas = 0;
    // Espera a transição terminar e os autofocus agirem.
    _t = Timer(const Duration(milliseconds: 450), _conferir);
  }

  void _conferir() {
    if (!mounted) return;
    final atual = FocusManager.instance.primaryFocus;
    final semFoco = atual == null || atual is FocusScopeNode || atual.context == null;
    if (semFoco) {
      final escopo = atual is FocusScopeNode ? atual : FocusManager.instance.rootScope;
      // A lupa aparece antes do conteúdo: enquanto só houver ela, espera (até ~9 s)
      // para o foco começar na lista, e não tomar o autofocus do canal.
      final itens = escopo.traversalDescendants.toList();
      if (itens.isNotEmpty && itens.every((n) => n is NoLupa) && _esperas++ < 20) {
        _t = Timer(const Duration(milliseconds: 450), _conferir);
        return;
      }
      escopo.nextFocus();
      FocusManager.instance.applyFocusChangesIfNeeded();
      if (FocusManager.instance.primaryFocus is NoLupa) FocusManager.instance.primaryFocus!.nextFocus();
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    widget.mudancas.removeListener(_agendar);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
