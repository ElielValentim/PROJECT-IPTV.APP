import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import 'preferences.dart';

/// Armazenamento criptografado para senhas e credenciais das listas.
final armazenamentoSeguroProvider = Provider<FlutterSecureStorage>(
  (ref) => const FlutterSecureStorage(),
);

/// Identificador estável do aparelho (UUID gerado na primeira execução).
final deviceIdProvider = FutureProvider<String>((ref) async {
  final seguro = ref.read(armazenamentoSeguroProvider);
  final prefs = ref.read(sharedPrefsProvider);
  const chave = 'device_id';
  try {
    final salvo = await seguro.read(key: chave);
    if (salvo != null && salvo.isNotEmpty) return salvo;
    final novo = const Uuid().v4();
    await seguro.write(key: chave, value: novo);
    return novo;
  } catch (_) {
    // Alguns aparelhos antigos falham no Keystore: usa as preferências como reserva.
    final reserva = prefs.getString(chave);
    if (reserva != null) return reserva;
    final novo = const Uuid().v4();
    await prefs.setString(chave, novo);
    return novo;
  }
});
