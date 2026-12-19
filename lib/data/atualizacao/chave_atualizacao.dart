/// Chave **pública** Ed25519 que confere a atualização do Windows (APP-09).
///
/// O painel assina os 32 bytes brutos do sha256 de cada instalador de Windows
/// com a chave privada, que fica só no servidor (PAI-05) e nunca entra aqui. A
/// chave pública não é segredo.
///
/// Enquanto o painel não entregar a chave (PAI-05), os dois valores abaixo são
/// o marcador de pendência. Com ele:
/// - o build de release do Windows falha (`windows/runner/checar_chave_atualizacao.cmake`);
/// - o app recusa qualquer atualização do Windows ([chaveWindowsConfigurada]).
library;

/// Chave pública Ed25519 (32 bytes) em base64, informada pelo painel.
const chavePublicaWindowsBase64 = 'CHAVE_PUBLICA_PENDENTE';

/// Identificador da chave, informado pelo painel (campo `chave_id` da API).
const chaveIdWindows = 'CHAVE_PUBLICA_PENDENTE';

// Montado em pedaços para a trava de build achar só os valores acima.
const _marcador = 'CHAVE_PUBLICA_' 'PENDENTE';

/// `false` enquanto a chave do painel não foi gravada: nenhuma atualização do
/// Windows é executada.
bool get chaveWindowsConfigurada => chavePublicaWindowsBase64 != _marcador && chaveIdWindows != _marcador;
