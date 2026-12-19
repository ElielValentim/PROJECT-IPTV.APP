import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';

import 'chave_atualizacao.dart';

/// Argumentos do instalador Inno Setup (`tool\instalador_windows.iss`):
/// sem janelas, sem reiniciar o Windows e fechando o app aberto. O próprio
/// instalador reabre o app no fim (seção [Run]).
const argumentosInstaladorWindows = ['/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS'];

typedef ExecutarInstalador = Future<void> Function(String caminho, List<String> argumentos);

/// Atualização no Windows: confere o instalador baixado e só então executa.
///
/// Conferência, nesta ordem (qualquer falha = apaga o arquivo e não executa nada,
/// retorna `false`):
/// 1. `tamanho` da API igual ao do arquivo;
/// 2. `sha256` da API igual ao do arquivo, sem diferenciar maiúsculas e minúsculas;
/// 3. `chave_id` da API igual ao do app ([chaveIdWindows]);
/// 4. `assinatura` (base64) Ed25519 válida, com a chave pública do app, sobre os
///    **32 bytes brutos** do sha256 do arquivo (APP-09 / PAI-05).
///
/// Conferido: executa o instalador separado do app e fecha o app atual (o
/// instalador substitui os arquivos e reabre o app).
///
/// [chavePublicaBase64] e [chaveIdApp] só são trocados nos testes, com um par de
/// chaves gerado no próprio teste.
Future<bool> executarInstaladorWindows(
  File arquivo, {
  required int? tamanho,
  required String? sha256,
  required String? assinatura,
  required String? chaveId,
  String chavePublicaBase64 = chavePublicaWindowsBase64,
  String? chaveIdApp,
  ExecutarInstalador? executar,
  void Function()? fechar,
}) async {
  final conferido = await instaladorWindowsConfere(
    arquivo,
    tamanho: tamanho,
    sha256: sha256,
    assinatura: assinatura,
    chaveId: chaveId,
    chavePublicaBase64: chavePublicaBase64,
    chaveIdApp: chaveIdApp ?? (chaveWindowsConfigurada ? chaveIdWindows : null),
  );
  if (!conferido) {
    try {
      if (await arquivo.exists()) await arquivo.delete();
    } catch (_) {}
    return false;
  }
  try {
    await (executar ?? _executar)(arquivo.path, argumentosInstaladorWindows);
  } catch (_) {
    return false;
  }
  (fechar ?? _fechar)();
  return true;
}

/// Só a conferência (tamanho, sha256, chave e assinatura), sem apagar nem executar.
/// `chaveIdApp` nulo (chave do painel ainda não gravada) recusa sempre.
Future<bool> instaladorWindowsConfere(
  File arquivo, {
  required int? tamanho,
  required String? sha256,
  required String? assinatura,
  required String? chaveId,
  required String chavePublicaBase64,
  required String? chaveIdApp,
}) async {
  try {
    if (tamanho == null || sha256 == null || assinatura == null || chaveId == null || chaveIdApp == null) {
      return false;
    }
    if (chaveId.trim() != chaveIdApp) return false;
    if (!await arquivo.exists() || await arquivo.length() != tamanho) return false;
    final resumo = await arquivo.openRead().transform(crypto.sha256).first;
    if (resumo.toString().toLowerCase() != sha256.trim().toLowerCase()) return false;
    final chave = base64.decode(chavePublicaBase64.trim());
    final sinal = base64.decode(assinatura.trim());
    if (chave.length != 32 || sinal.length != 64) return false;
    return await Ed25519().verify(
      resumo.bytes,
      signature: Signature(sinal, publicKey: SimplePublicKey(chave, type: KeyPairType.ed25519)),
    );
  } catch (_) {
    // Base64 malformado, chave inválida ou erro de leitura: recusa.
    return false;
  }
}

Future<void> _executar(String caminho, List<String> argumentos) async {
  await Process.start(caminho, argumentos, mode: ProcessStartMode.detached);
}

void _fechar() => exit(0);
