# Release do VNEXUS TV: gera SÓ o APK universal, assinado com a chave de release,
# e copia para dist\vnexustv-<versão>-universal.apk (DECISOES nº 43).
#
# Uso (na pasta do app):  powershell -ExecutionPolicy Bypass -File tool\gerar_apk.ps1
#
# Nada de --split-per-abi: os APKs por arquitetura recebem build 1008/2008 e
# travam as atualizações pelo painel. O script nunca mostra a senha.

# Continue: ferramentas nativas (flutter, apksigner) escrevem avisos no stderr; os erros
# são conferidos um a um pelo código de saída.
$ErrorActionPreference = 'Continue'
$raiz = Split-Path -Parent $PSScriptRoot
Set-Location $raiz

function Parar([string]$msg) {
    Write-Host ''
    Write-Host "ERRO: $msg" -ForegroundColor Red
    exit 1
}

# ---------------------------------------------------------------- versão e build
$linha = Select-String -Path 'pubspec.yaml' -Pattern '^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$' | Select-Object -First 1
if (-not $linha) { Parar 'Não achei "version: x.y.z+build" no pubspec.yaml.' }
$versao = $linha.Matches[0].Groups[1].Value
$build = $linha.Matches[0].Groups[2].Value
Write-Host "VNEXUS TV $versao (build $build)" -ForegroundColor Cyan

# ---------------------------------------------------------------- chave de release
$kp = Join-Path $raiz 'android\key.properties'
if (-not (Test-Path $kp)) {
    Parar 'android\key.properties não existe. Veja docs\COMO_CRIAR_KEYSTORE.md.'
}
if (Select-String -Path $kp -SimpleMatch 'SUA_SENHA' -Quiet) {
    Parar 'android\key.properties ainda tem SUA_SENHA. Preencha a senha da chave e rode de novo.'
}
foreach ($campo in 'storePassword', 'keyPassword', 'keyAlias', 'storeFile') {
    # Só confere se o campo existe e não está vazio; o valor nunca é mostrado.
    if (-not (Select-String -Path $kp -Pattern "^\s*$campo\s*=\s*\S" -Quiet)) {
        Parar "android\key.properties sem o campo $campo."
    }
}
$storeFile = ((Select-String -Path $kp -Pattern '^\s*storeFile\s*=\s*(.+)$').Matches[0].Groups[1].Value).Trim() -replace '\\\\', '\'
if (-not (Test-Path $storeFile)) { Parar 'O storeFile do key.properties não aponta para um arquivo que existe.' }
if (-not (Test-Path 'env.json')) { Parar 'env.json não existe (precisa dele para o --dart-define-from-file).' }

# ---------------------------------------------------------------- ferramentas do SDK
$sdk = $env:ANDROID_HOME
if (-not $sdk -and (Test-Path 'android\local.properties')) {
    $l = Select-String -Path 'android\local.properties' -Pattern '^sdk\.dir=(.+)$' | Select-Object -First 1
    if ($l) { $sdk = ($l.Matches[0].Groups[1].Value -replace '\\:', ':') -replace '\\\\', '\' }
}
if (-not $sdk) { $sdk = Join-Path $env:USERPROFILE 'scoop\apps\android-clt\current' }
$bt = Get-ChildItem (Join-Path $sdk 'build-tools') -Directory -ErrorAction SilentlyContinue |
    Sort-Object { [version]($_.Name -replace '[^0-9.]', '') } -Descending | Select-Object -First 1
if (-not $bt) { Parar "Não achei build-tools no SDK ($sdk)." }
$apksigner = Join-Path $bt.FullName 'apksigner.bat'
$aapt2 = Join-Path $bt.FullName 'aapt2.exe'

# ---------------------------------------------------------------- build
$saidaFlutter = Join-Path $raiz 'build\app\outputs\flutter-apk'
$apk = Join-Path $saidaFlutter 'app-release.apk'
if (Test-Path $apk) { Remove-Item $apk -Force }
Write-Host 'Gerando o APK universal (alguns minutos)...' -ForegroundColor Cyan
& flutter build apk --release --dart-define-from-file=env.json
if ($LASTEXITCODE -ne 0) { Parar 'O flutter build falhou (veja as mensagens acima). Se falar de keystore/senha, confira o key.properties.' }
if (-not (Test-Path $apk)) { Parar "O build terminou mas não achei $apk." }

# ---------------------------------------------------------------- assinatura e versão
$cert = & $apksigner verify --print-certs $apk 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) { Parar "O apksigner recusou o APK:`n$cert" }
$dn = ($cert -split "`r?`n" | Where-Object { $_ -match 'Signer #1 certificate DN:' } | Select-Object -First 1)
if (-not $dn) { Parar 'O apksigner não mostrou o certificado.' }
if ($dn -match 'CN=Android Debug') { Parar 'O APK saiu assinado com a chave de DEBUG. Confira o android\key.properties.' }

$pkg = (& $aapt2 dump badging $apk 2>$null | Select-String -Pattern "^package:" | Select-Object -First 1).Line
$vName = [regex]::Match($pkg, "versionName='([^']*)'").Groups[1].Value
$vCode = [regex]::Match($pkg, "versionCode='([^']*)'").Groups[1].Value
if ($vName -ne $versao) { Parar "versionName do APK ($vName) diferente do pubspec ($versao)." }
if ($vCode -ne $build) { Parar "versionCode do APK ($vCode) diferente do build do pubspec ($build). Foi gerado por arquitetura?" }

# ---------------------------------------------------------------- cópia para dist\
$dist = Join-Path $raiz 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null
$nome = "vnexustv-$versao-universal.apk"
$final = Join-Path $dist $nome
Copy-Item $apk $final -Force

# Limpa APKs por arquitetura que tenham sobrado (nunca vão para aparelho nem painel).
$sobras = @()
$sobras += Get-ChildItem $saidaFlutter -Filter 'app-*-release.apk*' -ErrorAction SilentlyContinue
$sobras += Get-ChildItem $dist -Filter '*.apk' -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match 'armeabi|arm64|x86' }
foreach ($s in $sobras) {
    Remove-Item $s.FullName -Force
    Write-Host "Apagado (por arquitetura): $($s.Name)" -ForegroundColor DarkGray
}

# ---------------------------------------------------------------- resumo para o painel
$tam = (Get-Item $final).Length
$sha = (Get-FileHash $final -Algorithm SHA256).Hash.ToLower()
Write-Host ''
Write-Host 'APK pronto (assinado com a chave de release):' -ForegroundColor Green
Write-Host "  Arquivo ......... dist\$nome"
Write-Host "  Assinatura ...... $($dn -replace '^.*DN:\s*', '')"
Write-Host ''
Write-Host 'Para o painel (Versões do app -> Android e Fire TV):' -ForegroundColor Green
Write-Host "  Versão .......... $versao"
Write-Host "  Código do build . $build"
Write-Host "  Tamanho (bytes) . $tam"
Write-Host "  sha256 .......... $sha"
