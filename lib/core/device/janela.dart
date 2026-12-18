import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Tela cheia da janela no Windows (`windows/runner/flutter_window.cpp`).
/// No Android não faz nada: lá valem a orientação e o modo imersivo
/// ([Orientacao]).
class Janela {
  Janela._();

  static const _canal = MethodChannel('br.com.vnexustv/janela');

  static bool get _windows => !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

  /// A janela está em tela cheia (o Esc sai dela antes de voltar).
  static bool get ligada => _ligada;
  static bool _ligada = false;

  /// Liga ou desliga a tela cheia (sem borda, cobrindo o monitor da janela).
  static Future<void> telaCheia(bool ligar) async {
    if (!_windows) return;
    _ligada = ligar;
    try {
      await _canal.invokeMethod<void>('telaCheia', {'ligar': ligar});
    } catch (_) {}
  }
}
