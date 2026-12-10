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

  /// Chamar na PRIMEIRA linha do `main()`, antes de qualquer
  /// `WidgetsFlutterBinding.ensureInitialized()` (inclusive de plugins).
  static WidgetsBinding garantir() {
    if (!_criado) {
      VnBinding._();
      _criado = true;
    }
    return WidgetsBinding.instance;
  }

  static bool _criado = false;

  /// Valor que o Android mandou (só para diagnóstico).
  static bool get sistemaPediuSemAnimacao =>
      WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;

  @override
  bool get disableAnimations => false;
}

/// Linha do relatório de diagnóstico e do log de abertura.
String linhaAnimacoesDoSistema([bool? pediuSem]) => (pediuSem ?? VnBinding.sistemaPediuSemAnimacao)
    ? 'Animações do sistema: desligadas (o app ignora)'
    : 'Animações do sistema: ligadas (o app ignora)';
