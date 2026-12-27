; Agent virtuel SecureeTech, installé seul (sans OptiPC). Compilé et signé par le workflow « OptiPC release » du dépôt secureetech-pdf.
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#define Nom "Agent virtuel SecureeTech"

[Setup]
; Windows rafraîchit ses icônes à la fin de l'installation (nouveau logo de l'Agent virtuel, 27/12/2026)
ChangesAssociations=yes
AppId={{5D0A7C1E-93B4-4E0B-8B1C-6A41F2C7D9A3}
AppName={#Nom}
AppVersion={#AppVersion}
AppVerName={#Nom} {#AppVersion}
AppPublisher=H2OCONSULTING - FZCO (SecureeTech)
AppPublisherURL=https://secureetech.com/
AppSupportURL=https://secureetech.com/
VersionInfoVersion={#AppVersion}
VersionInfoCompany=H2OCONSULTING - FZCO
VersionInfoDescription=Installation de l'Agent virtuel SecureeTech
DefaultDirName={autopf}\SecureeTech\Agent virtuel
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir=..\Setup
OutputBaseFilename=AgentVirtuel-Setup
SetupIconFile=..\app\agent\agent.ico
UninstallDisplayIcon={app}\AgentVirtuel.exe
UninstallDisplayName={#Nom}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=no
#ifdef Sign
SignTool=sslcom
SignedUninstaller=yes
#endif

[Languages]
Name: "french"; MessagesFile: "compiler:Languages\French.isl"

[Files]
Source: "..\build\AgentVirtuel.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "MicrosoftEdgeWebview2Setup.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall; Check: NeedsWebView2

[Icons]
Name: "{autoprograms}\{#Nom}"; Filename: "{app}\AgentVirtuel.exe"
Name: "{commondesktop}\{#Nom}"; Filename: "{app}\AgentVirtuel.exe"; Comment: "Un souci avec l'ordinateur ? Cliquez ici."

[Run]
Filename: "{tmp}\MicrosoftEdgeWebview2Setup.exe"; Parameters: "/silent /install"; StatusMsg: "Installation du moteur d'affichage de Windows…"; Flags: waituntilterminated; Check: NeedsWebView2
Filename: "{app}\AgentVirtuel.exe"; Description: "Ouvrir l'Agent virtuel"; Flags: nowait postinstall skipifsilent runasoriginaluser

[UninstallRun]
Filename: "{sys}\taskkill.exe"; Parameters: "/F /T /IM AgentVirtuel.exe"; Flags: runhidden; RunOnceId: "KillAgent"

[Code]
function NeedsWebView2(): Boolean;
var
  V: String;
begin
  Result := True;
  if RegQueryStringValue(HKLM, 'SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}', 'pv', V) and (V <> '') and (V <> '0.0.0.0') then Result := False
  else if RegQueryStringValue(HKCU, 'Software\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}', 'pv', V) and (V <> '') and (V <> '0.0.0.0') then Result := False;
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Code: Integer;
begin
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /T /IM AgentVirtuel.exe', '', SW_HIDE, ewWaitUntilTerminated, Code);
  Sleep(500);
  Result := '';
end;
