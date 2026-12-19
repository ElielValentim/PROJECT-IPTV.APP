; Instalador Windows do VNEXUS TV (Inno Setup 6).
; Uso: primeiro `flutter build windows --release --dart-define-from-file=env.json`,
; depois `ISCC tool\instalador_windows.iss`. Saída em dist\.
; Sem assinatura digital (o aviso do SmartScreen é esperado).
; Versão: a mesma do pubspec.yaml (1.0.10+11). Para um instalador de teste
; local (nunca enviado): ISCC /DVersao=1.0.11 /DBuild=12 /O<pasta> ...
;
; Atualização automática (lib/data/atualizacao/instalador_windows.dart): o app
; baixa este instalador, confere tamanho e sha256, executa com
; /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /CLOSEAPPLICATIONS e fecha; o
; instalador instala por cima, na mesma pasta, e reabre o app ([Run]).

#ifndef Versao
  #define Versao "1.0.10"
#endif
#ifndef Build
  #define Build "11"
#endif
#define Produto "VNEXUS TV"
#define Exe "vnexus_tv.exe"
#define Origem "..\build\windows\x64\runner\Release"

[Setup]
; AppId fixo: NUNCA mude. É ele que faz a nova versão instalar por cima da antiga.
AppId={{69DB6E55-89B1-402C-B9F9-115A761C5B5B}
AppName={#Produto}
AppVersion={#Versao}
AppVerName={#Produto} {#Versao}
AppPublisher={#Produto}
VersionInfoVersion={#Versao}.{#Build}
VersionInfoProductName={#Produto}
VersionInfoProductVersion={#Versao}.{#Build}
VersionInfoDescription=Instalador do {#Produto}
DefaultDirName={autopf}\{#Produto}
DefaultGroupName={#Produto}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=vnexustv-windows-{#Versao}-{#Build}-setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#Exe}
UninstallDisplayName={#Produto}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
; Quem reabre o app é a [Run] (o Restart Manager abriria uma segunda cópia).
RestartApplications=no

[Languages]
Name: "ptbr"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Tasks]
Name: "atalho"; Description: "Criar atalho na área de trabalho"; Flags: unchecked

[Files]
; A pasta inteira do build: o .exe, as DLLs e a pasta data.
Source: "{#Origem}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#Produto}"; Filename: "{app}\{#Exe}"
Name: "{autodesktop}\{#Produto}"; Filename: "{app}\{#Exe}"; Tasks: atalho

[Run]
; Sem skipifsilent: na atualização silenciosa o app também é reaberto.
Filename: "{app}\{#Exe}"; Description: "Abrir o {#Produto}"; Flags: nowait postinstall
