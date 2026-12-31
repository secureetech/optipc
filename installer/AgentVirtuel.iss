; Agent virtuel SecureeTech : logiciel à part, avec sa propre clé (SA-…). Compilé et signé par le workflow « OptiPC release » du dépôt secureetech-pdf.
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif
#define Nom "Agent virtuel SecureeTech"

[Setup]
; Windows rafraîchit ses icônes à la fin de l'installation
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

[Dirs]
; Dates des messages « autres logiciels », communes a tous les logiciels SecureeTech : jamais plus d'un message toutes les deux semaines.
Name: "{commonappdata}\SecureeTech\Messages"; Permissions: users-modify

[Files]
Source: "..\build\AgentVirtuel.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "MicrosoftEdgeWebview2Setup.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall; Check: NeedsWebView2

[InstallDelete]
; anciens noms, quand l'agent était livré avec OptiPC
Type: files; Name: "{commondesktop}\Agent virtuel SecureeTech.lnk"
Type: files; Name: "{autoprograms}\Agent virtuel SecureeTech.lnk"

[Icons]
Name: "{autoprograms}\Agent virtuel"; Filename: "{app}\AgentVirtuel.exe"
; Posée à la première installation. Si le client l'enlève, les mises à jour ne la remettent pas.
Name: "{commondesktop}\Agent virtuel"; Filename: "{app}\AgentVirtuel.exe"; Comment: "Un souci avec l'ordinateur ? Cliquez ici."; Check: IconeVoulue

[Run]
Filename: "{tmp}\MicrosoftEdgeWebview2Setup.exe"; Parameters: "/silent /install"; StatusMsg: "Installation du moteur d'affichage de Windows…"; Flags: waituntilterminated; Check: NeedsWebView2
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -Command ""$s=New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit ([TimeSpan]::Zero); $b=New-ScheduledTaskAction -Execute '{app}\AgentVirtuel.exe' -Argument '-bouee'; Register-ScheduledTask -TaskName 'Agent virtuel - Bouee' -Action $b -Trigger (New-ScheduledTaskTrigger -AtLogOn) -Settings $s -Principal (New-ScheduledTaskPrincipal -GroupId 'S-1-5-32-545' -RunLevel Limited) -Force; $m=New-ScheduledTaskAction -Execute '{app}\AgentVirtuel.exe' -Argument '-maj'; $t=New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(20) -RepetitionInterval (New-TimeSpan -Hours 3); Register-ScheduledTask -TaskName 'Agent virtuel - Mises a jour' -Action $m -Trigger $t -Settings $s -Principal (New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest) -Force; Start-ScheduledTask -TaskName 'Agent virtuel - Bouee'"""; StatusMsg: "La bouée dans la barre des tâches…"; Flags: runhidden waituntilterminated
Filename: "{app}\AgentVirtuel.exe"; Description: "Ouvrir l'Agent virtuel"; Flags: nowait postinstall skipifsilent runasoriginaluser

[UninstallRun]
Filename: "{sys}\taskkill.exe"; Parameters: "/F /T /IM AgentVirtuel.exe"; Flags: runhidden; RunOnceId: "KillAgent"
Filename: "{sys}\schtasks.exe"; Parameters: "/Delete /TN ""Agent virtuel - Bouee"" /F"; Flags: runhidden; RunOnceId: "TacheBouee"
Filename: "{sys}\schtasks.exe"; Parameters: "/Delete /TN ""Agent virtuel - Mises a jour"" /F"; Flags: runhidden; RunOnceId: "TacheMaj"

[UninstallDelete]
Type: filesandordirs; Name: "{app}\maj"

#define Soi "agent"
#include "Recommande.iss"

[Code]
function SansAgent(): Boolean; begin Result := not Present('{5D0A7C1E-93B4-4E0B-8B1C-6A41F2C7D9A3}'); end;

var
  Icone: Boolean;

{ Premiere installation, ou icone encore presente (ancien ou nouveau nom). L'agent recu avec OptiPC avait note qu'il l'avait deja posee. }
function InitializeSetup(): Boolean;
begin
  Icone := FileExists(ExpandConstant('{commondesktop}\Agent virtuel.lnk')) or FileExists(ExpandConstant('{commondesktop}\Agent virtuel SecureeTech.lnk'))
    or (SansAgent() and not RegValueExists(HKLM, 'SOFTWARE\SecureeTech\OptiPC', 'AgentBureau'));
  Result := True;
end;

function IconeVoulue(): Boolean;
begin
  Result := Icone;
end;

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

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then InstallerLesAutres();
end;
