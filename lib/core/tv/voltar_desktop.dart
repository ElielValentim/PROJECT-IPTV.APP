import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../device/janela.dart';
import 'entrada_windows.dart';

/// Esc como Voltar no Windows. Na TV e no celular (Android) o Voltar é o do
/// sistema e nada muda.
///
/// - Tela cheia da janela (player): o Esc só sai da tela cheia.
/// - Diálogos, menus e gavetas: o Esc continua fechando (atalho padrão do Flutter).
/// - Páginas: o Esc faz o mesmo que o Voltar do sistema (despachante do Router),
///   passando pelos `PopScope` do app (player, AppShell...).
/// Quem trata o Esc antes (campo em edição) continua tratando.
class VoltarDesktop extends StatelessWidget {
  const VoltarDesktop({super.key, required this.child, this.ativo});

  final Widget child;

  /// Liga o comportamento. Padrão: só no Windows.
  final bool? ativo;

  static bool get noWindows => entradaWindows;

  static KeyEventResult _tecla(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.escape) return KeyEventResult.ignored;
    if (Janela.ligada) {
      Janela.telaCheia(false);
      return KeyEventResult.handled;
    }
    // Diálogo, menu ou gaveta por cima: deixa o atalho padrão (DismissIntent) fechar.
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return KeyEventResult.ignored;
    if (ModalRoute.of(ctx) is PopupRoute) return KeyEventResult.ignored;
    voltar(ctx);
    return KeyEventResult.handled;
  }

  /// Mesmo caminho do Voltar do Android: o despachante do Router (go_router).
  static void voltar(BuildContext ctx) {
    final despachante = Router.maybeOf(ctx)?.backButtonDispatcher;
    if (despachante != null) {
      despachante.invokeCallback(SynchronousFuture<bool>(false));
    } else {
      Navigator.maybeOf(ctx)?.maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!(ativo ?? noWindows)) return child;
    return Focus(canRequestFocus: false, skipTraversal: true, onKeyEvent: _tecla, child: child);
  }
}
