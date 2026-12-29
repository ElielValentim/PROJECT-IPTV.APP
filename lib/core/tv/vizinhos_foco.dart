import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Vizinhos explícitos de foco para as setas, **só no Windows**.
///
/// No Android (TV e celular) e nos outros sistemas [VizinhosFoco] e
/// [VizinhosFoco.marca] devolvem a tela como está: a busca direcional do
/// Flutter continua igual.
///
/// No Windows cada item marcado com [VizinhosFoco.marca] fica num
/// [FocusTraversalGroup] próprio (o grupo mais próximo é o que decide as
/// setas), cuja política consulta [vizinhos] antes da busca padrão, que
/// continua procurando na tela inteira. Para cada id e direção:
/// - id de outro item: o foco vai para ele;
/// - `null`: o foco fica onde está;
/// - direção ausente: busca padrão do Flutter.
/// Vale também para o `focusInDirection` do campo em edição (`TvTextField`).
class VizinhosFoco extends StatefulWidget {
  const VizinhosFoco({super.key, required this.vizinhos, required this.child, this.ativo});

  final Map<String, Map<TraversalDirection, String?>> vizinhos;
  final Widget child;

  /// Liga os vizinhos. Padrão: só no Windows.
  final bool? ativo;

  /// Diálogo com campo(s) e dois botões (`Cancelar` à esquerda, o principal à
  /// direita): do último campo, ↓ leva ao principal (APP-04).
  static const dialogo = <String, Map<TraversalDirection, String?>>{
    'campo': {TraversalDirection.down: 'principal'},
    'cancelar': {
      TraversalDirection.up: 'campo',
      TraversalDirection.right: 'principal',
      TraversalDirection.left: null,
    },
    'principal': {
      TraversalDirection.up: 'campo',
      TraversalDirection.left: 'cancelar',
      TraversalDirection.right: null,
    },
  };

  static bool get noWindows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  /// Marca [child] com [id] (só tem efeito dentro de um [VizinhosFoco] ligado).
  static Widget marca(String id, Widget child) => _Marca(id: id, child: child);

  @override
  State<VizinhosFoco> createState() => _VizinhosFocoState();
}

class _VizinhosFocoState extends State<VizinhosFoco> {
  final Map<String, FocusNode> _nos = {};
  late final _politica = _Politica(this);

  @override
  Widget build(BuildContext context) {
    if (!(widget.ativo ?? VizinhosFoco.noWindows)) return widget.child;
    return _Registro(nos: _nos, politica: _politica, child: widget.child);
  }
}

class _Registro extends InheritedWidget {
  const _Registro({required this.nos, required this.politica, required super.child});
  final Map<String, FocusNode> nos;
  final FocusTraversalPolicy politica;

  @override
  bool updateShouldNotify(_Registro old) => false;
}

class _Marca extends StatefulWidget {
  const _Marca({required this.id, required this.child});
  final String id;
  final Widget child;

  @override
  State<_Marca> createState() => _MarcaState();
}

class _MarcaState extends State<_Marca> {
  late final FocusNode _no = FocusNode(debugLabel: 'vizinho-${widget.id}', canRequestFocus: false, skipTraversal: true);
  Map<String, FocusNode>? _nos;

  @override
  void dispose() {
    if (_nos?[widget.id] == _no) _nos!.remove(widget.id);
    _no.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reg = context.getInheritedWidgetOfExactType<_Registro>();
    if (reg == null) return widget.child;
    _nos = reg.nos..[widget.id] = _no;
    return FocusTraversalGroup(
      policy: reg.politica,
      child: Focus(focusNode: _no, canRequestFocus: false, skipTraversal: true, child: widget.child),
    );
  }
}

class _Politica extends ReadingOrderTraversalPolicy {
  _Politica(this._estado);
  final _VizinhosFocoState _estado;

  @override
  bool inDirection(FocusNode atual, TraversalDirection direcao) {
    for (final e in _estado._nos.entries) {
      if (atual != e.value && !atual.ancestors.contains(e.value)) continue;
      final regra = _estado.widget.vizinhos[e.key];
      if (regra == null || !regra.containsKey(direcao)) break;
      final alvoId = regra[direcao];
      if (alvoId == null) return false;
      final alvo = _estado._nos[alvoId]?.traversalDescendants.where((n) => n.canRequestFocus).firstOrNull;
      if (alvo == null) break;
      requestFocusCallback(
        alvo,
        alignmentPolicy: direcao == TraversalDirection.up || direcao == TraversalDirection.left
            ? ScrollPositionAlignmentPolicy.keepVisibleAtStart
            : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      return true;
    }
    return super.inDirection(atual, direcao);
  }
}
