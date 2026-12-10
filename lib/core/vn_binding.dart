import 'package:flutter/widgets.dart';

/// Binding do app: as animações nunca são encurtadas pela configuração do sistema.
///
/// Com "Remover animações" (Acessibilidade), escala de animação desligada ou
/// alguns modos de economia, o Android avisa `disableAnimations` e o Flutter
/// encurta para 5% do tempo todo controle com [AnimationBehavior.normal],
/// inclusive os de dentro de `AnimatedContainer`, `AnimatedOpacity` e
/// `TweenAnimationBuilder`. No celular do Eliel isso fazia o carrossel pular
/// de um cartão para o outro em um quadro.
///
/// Os controles do próprio app já usam `vnControlador` (preserve); este binding
/// cobre as animações implícitas, que não deixam escolher o comportamento.
/// Quem reduz movimento é a opção "Reduzir animações" do app (só tira
/// desfoque, nunca muda tempos). Decisão registrada no DECISOES.
class VnBinding extends WidgetsFlutterBinding {
  VnBinding._();

  /// Chamar na primeira linha do `main`, no lugar de `WidgetsFlutterBinding.ensureInitialized()`.
  static WidgetsBinding ensureInitialized() {
    _iniciado ??= VnBinding._();
    return WidgetsBinding.instance;
  }

  static VnBinding? _iniciado;

  @override
  bool get disableAnimations => false;
}

/// O sistema pediu "sem animações"? (só para conferência no diagnóstico)
bool get sistemaPedeSemAnimacoes => WidgetsBinding
    .instance
    .platformDispatcher
    .accessibilityFeatures
    .disableAnimations;

/// Linha do relatório de diagnóstico e do log de abertura.
String linhaAnimacoesDoSistema([bool? pedeSem]) =>
    (pedeSem ?? sistemaPedeSemAnimacoes)
    ? 'Animações do sistema: desligadas (o app mantém os tempos do protótipo)'
    : 'Animações do sistema: normais';
