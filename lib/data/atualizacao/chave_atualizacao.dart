/// Chave **pública** Ed25519 que confere a atualização do Windows (APP-09).
///
/// O painel assina os 32 bytes brutos do sha256 de cada instalador de Windows
/// com a chave privada, que fica só no servidor (PAI-05) e nunca entra aqui. A
/// chave pública não é segredo.
///
/// Chave `win-1`, entregue pelo painel no PAI-05 (19/12/2026, commit `4f04472`
/// do painel). Se algum dia um valor voltar a ser o marcador de pendência, o
/// build de release do Windows falha (`windows/checar_chave_atualizacao.cmake`)
/// e o app recusa qualquer atualização do Windows ([chaveWindowsConfigurada]).
library;

/// Chave pública Ed25519 (32 bytes) em base64, informada pelo painel.
const chavePublicaWindowsBase64 = 'QvjlLCwcuzfAsvVRI33NdDswmwDRT0rhesAwuPEnXdI=';

/// Identificador da chave, informado pelo painel (campo `chave_id` da API).
const chaveIdWindows = 'win-1';

// Montado em pedaços para a trava de build achar só os valores acima.
const _marcador = 'CHAVE_PUBLICA_' 'PENDENTE';

/// `false` enquanto a chave do painel não foi gravada: nenhuma atualização do
/// Windows é executada.
bool get chaveWindowsConfigurada => chavePublicaWindowsBase64 != _marcador && chaveIdWindows != _marcador;
