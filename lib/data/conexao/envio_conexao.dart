import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/device/device_profile.dart';
import '../../core/versao.dart';
import '../atualizacao/versao_publicada.dart';
import '../local/armazenamento_seguro.dart';
import '../local/preferences.dart';
import '../supabase/auth_repository.dart';
import 'medidas.dart';

/// Envia as medições (`registrar_conexao`). Com a chave desligada, nada é
/// enviado **nem guardado** para depois.
class EnvioConexao {
  EnvioConexao({required this.prefs, required this.rpc, this.ligado = envioConexaoLigado, DateTime Function()? agora})
    : _agora = agora ?? DateTime.now;

  final SharedPreferences prefs;
  final Future<Object?> Function(Map<String, Object?> dados) rpc;
  final bool ligado;
  final DateTime Function() _agora;

  static const _chave = 'conexao.fila';
  static const validade = Duration(days: 90);
  static const maxPorDia = 20;

  List<Map<String, Object?>> _fila() {
    try {
      return [for (final s in prefs.getStringList(_chave) ?? const <String>[]) Map<String, Object?>.from(jsonDecode(s) as Map)];
    } catch (_) {
      return [];
    }
  }

  Future<void> _gravar(List<Map<String, Object?>> f) =>
      f.isEmpty ? prefs.remove(_chave) : prefs.setStringList(_chave, [for (final m in f) jsonEncode(m)]);

  Future<void> registrar(Map<String, Object?>? dados) async {
    if (!ligado || dados == null) return;
    final f = _fila();
    final dia = (dados['p_medido_em']! as String).substring(0, 10);
    if (f.where((m) => '${m['p_medido_em']}'.startsWith(dia)).length < maxPorDia) {
      f.add(dados);
      await _gravar(f);
    }
    await enviar();
  }

  /// `ok: true` tira da fila, guardado ou não. Erro (sem login, sem rede): espera.
  Future<void> enviar() async {
    if (!ligado) return;
    final f = _fila()
      ..removeWhere((m) {
        final d = DateTime.tryParse('${m['p_medido_em']}');
        return d == null || _agora().difference(d) > validade;
      });
    try {
      while (f.isNotEmpty) {
        final r = await rpc(f.first);
        if (r is! Map || r['ok'] != true) break;
        f.removeAt(0);
      }
    } catch (_) {}
    await _gravar(f);
  }
}

final envioConexaoProvider = Provider<EnvioConexao>((ref) => EnvioConexao(
  prefs: ref.read(sharedPrefsProvider),
  rpc: (dados) async {
    final sb = ref.read(supabaseProvider);
    if (sb == null || sb.auth.currentSession == null) return null;
    return sb.rpc<dynamic>('registrar_conexao', params: dados).timeout(const Duration(seconds: 15));
  },
));

/// Entrega o resultado do teste ao envio (que só faz algo com a chave ligada).
Future<void> registrarResultado(WidgetRef ref, ResultadoConexao r) async {
  if (!envioConexaoLigado) return;
  try {
    await ref.read(envioConexaoProvider).registrar(r.paraRpc(
      deviceId: await ref.read(deviceIdProvider.future),
      versaoApp: AppVersao.versao,
      plataforma: plataformaDaApi(ref.read(deviceProfileProvider).plataforma),
    ));
  } catch (e) {
    debugPrint('Medição de conexão: não registrou (${e.runtimeType})');
  }
}
