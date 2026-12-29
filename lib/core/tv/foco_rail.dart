import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../widgets/vn/vn_estrutura.dart' show NoLupa;
import 'entrada_windows.dart';

/// Liga o menu lateral da TV ao conteúdo (PROMPT L, DECISOES 56).
///
/// O conteúdo do `AppShell` fica num `Navigator` aninhado (ShellRoute do
/// go_router), e cada página tem o seu próprio `FocusScope`. A busca de foco
/// direcional do Flutter não sai do escopo da página, então a seta para a
/// esquerda nunca chegava ao menu. Aqui:
/// - **esquerda no conteúdo:** primeiro tenta andar dentro do conteúdo; sem
///   nada à esquerda, vai para o item do menu mais próximo na altura (regra do
///   `move(dir)` do protótipo);
/// - **direita no menu:** volta para o último item focado no conteúdo (ou, se
///   ele não existe mais, para o primeiro item focável do conteúdo).
///
/// Quem já trata a seta (player, carrossel, campo de texto em edição) continua
/// tratando: só chegam aqui as teclas que ninguém usou.
class FocoRailTv extends StatefulWidget {
  const FocoRailTv({super.key, required this.rail, required this.conteudo});

  final Widget rail;
  final Widget conteudo;

  @override
  State<FocoRailTv> createState() => _FocoRailTvState();
}

class _FocoRailTvState extends State<FocoRailTv> {
  final _noRail = FocusNode(debugLabel: 'menu lateral', canRequestFocus: false, skipTraversal: true);
  final _noConteudo = FocusNode(debugLabel: 'conteúdo', canRequestFocus: false, skipTraversal: true);
  FocusNode? _ultimoConteudo;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_mudouFoco);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_mudouFoco);
    _noRail.dispose();
    _noConteudo.dispose();
    super.dispose();
  }

  void _mudouFoco() {
    final f = FocusManager.instance.primaryFocus;
    if (f != null && f.ancestors.contains(_noConteudo)) _ultimoConteudo = f;
  }

  static bool _tecla(KeyEvent e, LogicalKeyboardKey k) =>
      (e is KeyDownEvent || e is KeyRepeatEvent) && e.logicalKey == k;

  /// Campo de texto em edição: a seta move o cursor (como o protótipo faz com INPUT).
  /// No Windows, com o cursor no começo do texto, a esquerda sai do campo.
  static bool _editandoTexto(FocusNode f) {
    final e = f.context?.findAncestorStateOfType<EditableTextState>();
    if (e == null) return false;
    final s = e.textEditingValue.selection;
    return !(entradaWindows && s.isCollapsed && s.baseOffset <= 0);
  }

  static List<FocusNode> _focaveis(FocusNode raiz) => [
    for (final n in raiz.traversalDescendants)
      if (n.canRequestFocus && !n.skipTraversal && n is! FocusScopeNode && n.context != null) n,
  ];

  /// Só em debug: de onde para onde o foco foi e quem tratou a tecla.
  void _log(String quem, FocusNode de, FocusNode para) {
    if (kDebugMode) debugPrint('Foco TV ($quem): ${de.debugLabel ?? de.rect} → ${para.debugLabel ?? para.rect}');
  }

  /// Direita a partir de um item abaixo do cabeçalho: a lupa não toma o lugar do
  /// conteúdo só por estar mais perto (primeiro canal → "Tela cheia").
  KeyEventResult _direitaSemLupa() {
    final f = FocusManager.instance.primaryFocus;
    if (f == null || !f.ancestors.contains(_noConteudo) || _editandoTexto(f)) return KeyEventResult.ignored;
    final itens = _focaveis(_noConteudo);
    final lupa = itens.whereType<NoLupa>().firstOrNull;
    final de = f.rect;
    if (lupa == null || de.top < lupa.rect.bottom) return KeyEventResult.ignored;
    if (!f.focusInDirection(TraversalDirection.right)) return KeyEventResult.ignored;
    FocusManager.instance.applyFocusChangesIfNeeded();
    if (lupa.hasPrimaryFocus) {
      final alvo = maisProximoNaDirecao(de, [for (final n in itens) if (n is! NoLupa) (n, n.rect)], TraversalDirection.right);
      if (alvo != null) {
        // Esquece o passo até a lupa, senão a próxima seta parte de um caminho que não houve.
        FocusTraversalGroup.maybeOf(f.context!)?.invalidateScopeData(f.nearestScope!);
        alvo.requestFocus();
      }
    }
    return KeyEventResult.handled;
  }

  KeyEventResult _teclaConteudo(FocusNode _, KeyEvent e) {
    if (_tecla(e, LogicalKeyboardKey.arrowRight)) return _direitaSemLupa();
    if (!_tecla(e, LogicalKeyboardKey.arrowLeft)) return KeyEventResult.ignored;
    final f = FocusManager.instance.primaryFocus;
    if (f == null || !f.ancestors.contains(_noConteudo) || _editandoTexto(f)) return KeyEventResult.ignored;
    if (f.focusInDirection(TraversalDirection.left)) return KeyEventResult.handled;
    final alvo = maisProximoNaDirecao(f.rect, _focaveis(_noRail).map((n) => (n, n.rect)), TraversalDirection.left);
    if (alvo == null) return KeyEventResult.ignored;
    alvo.requestFocus();
    _log('esquerda → menu', f, alvo);
    return KeyEventResult.handled;
  }

  KeyEventResult _teclaRail(FocusNode _, KeyEvent e) {
    if (!_tecla(e, LogicalKeyboardKey.arrowRight)) return KeyEventResult.ignored;
    final ultimo = _ultimoConteudo;
    final conteudo = _focaveis(_noConteudo);
    FocusNode? alvo;
    if (ultimo != null && conteudo.contains(ultimo)) {
      alvo = ultimo;
    } else if (conteudo.isNotEmpty) {
      // Primeiro item focável do conteúdo: o de cima, e à esquerda na mesma altura.
      final semLupa = [for (final n in conteudo) if (n is! NoLupa) n];
      alvo = ((semLupa.isEmpty ? conteudo : semLupa)
            ..sort((a, b) {
              final t = a.rect.top.compareTo(b.rect.top);
              return t != 0 ? t : a.rect.left.compareTo(b.rect.left);
            }))
          .first;
    }
    if (alvo == null) return KeyEventResult.ignored;
    final de = FocusManager.instance.primaryFocus;
    alvo.requestFocus();
    if (de != null) _log('direita → conteúdo', de, alvo);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Focus(focusNode: _noRail, onKeyEvent: _teclaRail, child: widget.rail),
      Expanded(child: Focus(focusNode: _noConteudo, onKeyEvent: _teclaConteudo, child: widget.conteudo)),
    ],
  );
}

/// `move(dir)` do protótipo: entre os candidatos na direção da seta, o de menor
/// distância no eixo da seta + 3× o desvio no outro eixo (descontada a metade
/// média das alturas/larguras), com 6 px de tolerância.
@visibleForTesting
T? maisProximoNaDirecao<T>(Rect r, Iterable<(T, Rect)> candidatos, TraversalDirection dir) {
  final cx = r.center.dx, cy = r.center.dy;
  T? melhor;
  var bs = double.infinity;
  for (final (item, b) in candidatos) {
    final ok = switch (dir) {
      TraversalDirection.right => b.left >= r.right - 6,
      TraversalDirection.left => b.right <= r.left + 6,
      TraversalDirection.down => b.top >= r.bottom - 6,
      TraversalDirection.up => b.bottom <= r.top + 6,
    };
    if (!ok) continue;
    final h = dir == TraversalDirection.left || dir == TraversalDirection.right;
    final x = b.center.dx, y = b.center.dy;
    final main = h ? (x - cx).abs() : (y - cy).abs();
    final cross = h
        ? ((y - cy).abs() - (r.height + b.height) / 4).clamp(0, double.infinity)
        : ((x - cx).abs() - (r.width + b.width) / 4).clamp(0, double.infinity);
    final s = main + cross * 3;
    if (s < bs) {
      bs = s;
      melhor = item;
    }
  }
  return melhor;
}
