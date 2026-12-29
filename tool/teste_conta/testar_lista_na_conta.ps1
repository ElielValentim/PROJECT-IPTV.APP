# Teste da lista na conta (APP-10) com a conta de teste, no painel real.
# Usuário e senha vêm do arquivo da conta de teste (fora do repositório), direto
# para a memória: não aparecem, não são copiados e somem no fim.
#   -PrimeiroLogin só entra, registra o aparelho A e mostra o fim do device_id
#   -Ensaio        painel simulado, sem conta (lista própria)
#   -EnsaioAdmin   painel simulado, com lista enviada pelo admin
#   -Limpar        só apaga a lista fictícia, se ela tiver ficado na conta
param([switch]$PrimeiroLogin, [switch]$Ensaio, [switch]$EnsaioAdmin, [switch]$Limpar,
    [string]$Arquivo = '..\keystore\conta-teste\APP10.txt')
Set-Location (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
$codigo = 1
try {
    if ($Ensaio -or $EnsaioAdmin) {
        $env:VNX_TESTE_ENSAIO = if ($EnsaioAdmin) { 'admin' } else { 'usuario' }
    } else {
        if (-not (Test-Path $Arquivo)) { Write-Host 'Arquivo da conta de teste nao encontrado.'; exit 1 }
        foreach ($l in Get-Content $Arquivo -Encoding UTF8) {
            if ($l -match '^\s*usu.rio:\s*(\S+)\s*$') { $env:VNX_TESTE_USUARIO = ($Matches[1] -split '@')[0] }
            elseif ($l -match '^\s*senha:\s*(\S+)\s*$') { $env:VNX_TESTE_SENHA = $Matches[1] }
        }
        $l = $null; $Matches = $null
        if (-not $env:VNX_TESTE_USUARIO -or -not $env:VNX_TESTE_SENHA) { Write-Host 'O arquivo nao tem as linhas usuario e senha.'; exit 1 }
        if ($Limpar) { $env:VNX_TESTE_LIMPAR = '1' }
    }
    if ($PrimeiroLogin) { $env:VNX_TESTE_PRIMEIRO_LOGIN = '1' }
    flutter test --no-pub --dart-define-from-file=env.json tool/teste_conta/lista_na_conta_real.dart
    $codigo = $LASTEXITCODE
} finally {
    Remove-Item Env:VNX_TESTE_USUARIO, Env:VNX_TESTE_SENHA, Env:VNX_TESTE_LIMPAR, Env:VNX_TESTE_PRIMEIRO_LOGIN, Env:VNX_TESTE_ENSAIO -ErrorAction SilentlyContinue
}
exit $codigo
