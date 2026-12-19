import 'dart:io';

import 'versao_publicada.dart';

/// Argumentos do instalador Inno Setup (`tool\instalador_windows.iss`):
/// sem janelas, sem reiniciar o Windows e fechando o app aberto. O próprio
/// instalador reabre o app no fim (seção [Run]).
const argumentosInstaladorWindows = ['/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/CLOSEAPPLICATIONS'];

typedef ExecutarInstalador = Future<void> Function(String caminho, List<String> argumentos);

/// Atualização no Windows: confere o instalador baixado e só então executa.
///
/// - `tamanho` e `sha256` da API são obrigatórios: sem eles, ou se o arquivo não
///   bate, o arquivo é apagado e nada é executado (retorna `false`);
/// - conferido: executa o instalador separado do app e fecha o app atual
///   (o instalador substitui os arquivos e reabre o app).
Future<bool> executarInstaladorWindows(
  File arquivo, {
  required int? tamanho,
  required String? sha256,
  ExecutarInstalador? executar,
  void Function()? fechar,
}) async {
  if (tamanho == null || sha256 == null || !await arquivoConfere(arquivo, tamanho: tamanho, sha256: sha256)) {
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

Future<void> _executar(String caminho, List<String> argumentos) async {
  await Process.start(caminho, argumentos, mode: ProcessStartMode.detached);
}

void _fechar() => exit(0);
