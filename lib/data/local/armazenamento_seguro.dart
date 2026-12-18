import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'id_aparelho.dart';
import 'preferences.dart';

/// Armazenamento criptografado para senhas e credenciais das listas.
final armazenamentoSeguroProvider = Provider<FlutterSecureStorage>(
  (ref) => const FlutterSecureStorage(),
);

const _chaveDeviceId = 'device_id';

/// Valor do id novo que já foi migrado no servidor (`migrar_device_id`).
const chaveDeviceIdMigrado = 'device_id.migrado';

/// Canal nativo do aparelho: `androidId` (`MainActivity.kt`) e, no Windows,
/// `machineGuid` e `modelo` (`windows/runner/flutter_window.cpp`).
const canalAparelho = MethodChannel('br.com.vnexustv/aparelho');

/// `Settings.Secure.ANDROID_ID` pelo canal nativo (nulo fora do Android).
final androidIdProvider = FutureProvider<String?>((ref) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  try {
    return await canalAparelho.invokeMethod<String>('androidId');
  } catch (_) {
    return null;
  }
});

/// Windows: hash do MachineGuid (registro) ou, sem ele, do MachineId do
/// `device_info_plus`. Nulo fora do Windows ou sem nenhum dos dois. O valor
/// cru só passa pela memória até o hash.
final idWindowsProvider = FutureProvider<String?>((ref) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.windows) return null;
  String? guid;
  String? machineId;
  try {
    guid = await canalAparelho.invokeMethod<String>('machineGuid');
  } catch (_) {}
  if (!IdAparelho.idWindowsValido(guid)) {
    try {
      machineId = (await DeviceInfoPlugin().windowsInfo).deviceId;
    } catch (_) {}
  }
  return IdAparelho.idWindows(machineGuid: guid, machineId: machineId);
});

Future<String?> _lerGuardado(Ref ref) async {
  try {
    final v = await ref.read(armazenamentoSeguroProvider).read(key: _chaveDeviceId);
    if (v != null && v.isNotEmpty) return v;
  } catch (_) {}
  // Aparelhos antigos que falham no Keystore usam as preferências como reserva.
  return ref.read(sharedPrefsProvider).getString(_chaveDeviceId);
}

/// Grava o id guardado (Keystore e, de reserva, preferências).
Future<void> guardarDeviceId(FlutterSecureStorage seguro, SharedPreferences prefs, String id) async {
  try {
    await seguro.write(key: _chaveDeviceId, value: id);
  } catch (_) {}
  await prefs.setString(_chaveDeviceId, id);
}

/// Como o `device_id` foi decidido nesta abertura (inclui migração pendente).
final resolucaoDeviceIdProvider = FutureProvider<ResolucaoId>((ref) async {
  final androidId = await ref.read(androidIdProvider.future);
  final idWindows = await ref.read(idWindowsProvider.future);
  final antigo = await _lerGuardado(ref);
  final prefs = ref.read(sharedPrefsProvider);
  final novo = IdAparelho.idEstavel(androidId: androidId, idWindowsHash: idWindows);
  final r = IdAparelho.resolver(
    androidId: androidId,
    idWindowsHash: idWindows,
    antigo: antigo,
    migrado: novo != null && prefs.getString(chaveDeviceIdMigrado) == novo,
    gerarUuid: () => const Uuid().v4(),
  );
  if (r.guardar) await guardarDeviceId(ref.read(armazenamentoSeguroProvider), prefs, r.id);
  return r;
});

/// Identificador estável do aparelho: `sha256` do ANDROID_ID ou, no Windows,
/// do MachineGuid (sobrevive a reinstalar). Enquanto a migração do UUID antigo não acontece no servidor,
/// continua o UUID antigo, para o mesmo aparelho não virar dois.
final deviceIdProvider = FutureProvider<String>((ref) async => (await ref.watch(resolucaoDeviceIdProvider.future)).id);
