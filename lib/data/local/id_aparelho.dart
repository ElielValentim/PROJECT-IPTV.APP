import 'dart:convert';

import 'package:crypto/crypto.dart';

/// `device_id` a partir do `ANDROID_ID` (PROMPT K, item 1). O ANDROID_ID é fixo
/// por aparelho + usuário + chave de assinatura desde o Android 8: sobrevive a
/// desinstalar/instalar. Nunca vai puro para o servidor.
///
/// No Windows, o equivalente é o MachineGuid do registro (criado na instalação
/// do Windows; sobrevive a reinstalar o app), com outro prefixo no hash.
class IdAparelho {
  const IdAparelho._();

  /// Valor fixo de emuladores antigos (Android 2.2): não identifica nada.
  static const androidIdEmulador = '9774d56d682e549c';

  static bool androidIdValido(String? a) {
    final v = a?.trim().toLowerCase() ?? '';
    return v.isNotEmpty && v != androidIdEmulador && RegExp(r'^[0-9a-f]+$').hasMatch(v) && v.replaceAll('0', '').isNotEmpty;
  }

  /// `sha256("vnexustv:" + ANDROID_ID)`, 32 primeiros caracteres em hex.
  static String deAndroidId(String androidId) =>
      sha256.convert(utf8.encode('vnexustv:${androidId.trim().toLowerCase()}')).toString().substring(0, 32);

  /// Id do sistema no Windows (MachineGuid ou MachineId) que identifica algo:
  /// não vazio e não só zeros, traços e chaves.
  static bool idWindowsValido(String? v) {
    final t = v?.trim().toLowerCase() ?? '';
    return t.isNotEmpty && t.replaceAll(RegExp(r'[0{}\-\s]'), '').isNotEmpty;
  }

  /// `sha256("vnexustv:win:" + id)`, 32 primeiros caracteres em hex. O id do
  /// Windows (MachineGuid, ou MachineId de reserva) nunca vai puro para o servidor.
  static String deWindows(String id) =>
      sha256.convert(utf8.encode('vnexustv:win:${id.trim().toLowerCase()}')).toString().substring(0, 32);

  /// Windows: MachineGuid; sem ele, o MachineId do `device_info_plus`; sem
  /// nenhum, `null` (fica o UUID guardado).
  static String? idWindows({String? machineGuid, String? machineId}) {
    if (idWindowsValido(machineGuid)) return deWindows(machineGuid!);
    if (idWindowsValido(machineId)) return deWindows(machineId!);
    return null;
  }

  /// Id estável já em hash ([deAndroidId] ou [idWindows]), ou `null`.
  static String? idEstavel({String? androidId, String? idWindowsHash}) =>
      androidIdValido(androidId) ? deAndroidId(androidId!) : idWindowsHash;

  /// Decide qual `device_id` usar.
  /// - sem id estável ([androidId] válido ou [idWindowsHash]): o [antigo]
  ///   guardado (ou um novo, se não houver).
  /// - sem [antigo], ou igual ao novo, ou migração já feita: o novo.
  /// - [antigo] diferente e migração ainda não feita: continua o antigo (para
  ///   não duplicar o aparelho) e pede a migração.
  static ResolucaoId resolver({
    String? androidId,
    String? idWindowsHash,
    String? antigo,
    required bool migrado,
    required String Function() gerarUuid,
  }) {
    final antigoOk = antigo != null && antigo.trim().isNotEmpty ? antigo.trim() : null;
    final novo = idEstavel(androidId: androidId, idWindowsHash: idWindowsHash);
    if (novo == null) {
      return ResolucaoId(antigoOk ?? gerarUuid(), guardar: antigoOk == null);
    }
    if (antigoOk == null || antigoOk == novo || migrado) return ResolucaoId(novo, guardar: antigoOk != novo);
    return ResolucaoId(antigoOk, migrarPara: novo);
  }
}

class ResolucaoId {
  const ResolucaoId(this.id, {this.migrarPara, this.guardar = false});

  /// O `device_id` que o app usa agora.
  final String id;

  /// Id novo, quando falta chamar `migrar_device_id(id, migrarPara)`.
  final String? migrarPara;

  /// Gravar [id] como o id guardado.
  final bool guardar;

  bool get migracaoPendente => migrarPara != null;
}
