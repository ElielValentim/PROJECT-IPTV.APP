import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../data/local/preferences.dart';

/// Microfone da busca (decisão do Eliel, 10/12/2026): o protótipo desenha o
/// ícone `mic`; se o reconhecimento de voz do Android funcionar, ele funciona;
/// se não (TV Box/Fire TV sem serviço de voz, ou permissão negada de vez), some.
abstract class MotorVoz {
  /// O ícone deve aparecer? Não pede permissão.
  Future<bool> disponivel();

  /// Começa a ouvir em `pt_BR` (na 1ª vez, o sistema pede a permissão).
  /// Devolve `false` se não deu (permissão negada ou serviço indisponível).
  Future<bool> ouvir({required void Function(String texto, bool fim) onTexto, required VoidCallback onParou});

  Future<void> parar();
}

final motorVozProvider = Provider<MotorVoz>((ref) => MotorVozAndroid(ref.read(sharedPrefsProvider)));

class MotorVozAndroid implements MotorVoz {
  MotorVozAndroid(this._prefs);
  final SharedPreferences _prefs;
  static const _canal = MethodChannel('br.com.vnexustv/voz');
  static const _chavePediu = 'voz.pediu_permissao';
  final _stt = SpeechToText();
  VoidCallback? _onParou;

  @override
  Future<bool> disponivel() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      if (await _canal.invokeMethod<bool>('disponivel') != true) return false;
      if (await _canal.invokeMethod<bool>('permitido') == true) return true;
      // "Negada de vez" só faz sentido depois de já ter pedido uma vez.
      final pediu = _prefs.getBool(_chavePediu) == true;
      return !(pediu && await _canal.invokeMethod<bool>('negadaDeVez') == true);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> ouvir({required void Function(String texto, bool fim) onTexto, required VoidCallback onParou}) async {
    try {
      _onParou = onParou;
      await _prefs.setBool(_chavePediu, true);
      final ok = await _stt.initialize(
        onStatus: (s) {
          if (s == SpeechToText.doneStatus || s == SpeechToText.notListeningStatus) _onParou?.call();
        },
        onError: (_) => _onParou?.call(),
      );
      if (!ok || !await _stt.hasPermission) return false;
      await _stt.listen(
        onResult: (r) => onTexto(r.recognizedWords, r.finalResult),
        listenOptions: SpeechListenOptions(
          localeId: 'pt_BR',
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.search,
          listenFor: const Duration(seconds: 20),
          pauseFor: const Duration(seconds: 3),
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> parar() async {
    try {
      await _stt.stop();
    } catch (_) {}
  }
}
