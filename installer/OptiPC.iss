; ============================================================
;  OptiPC 2.0 - Installateur Inno Setup (SecureeTech)
;  Compile et signe automatiquement par GitHub Actions (workflow « OptiPC release » du depot secureetech-pdf) :
;    ISCC.exe /DAppVersion=2.0.0 installer\OptiPC.iss
;  Remplace proprement OptiPC V1 (meme AppId, meme dossier Program Files).
; ============================================================
#define AppName      "OptiPC"
#ifndef AppVersion
  #define AppVersion "2.0.0"
#endif
#define AppPublisher "H2OCONSULTING - FZCO (SecureeTech)"
#define AppURL       "https://secureetech.com/logiciel-optimisation-pc/"
#define AppExe       "OptiPC.exe"

[Setup]
; Windows rafraîchit ses icônes à la fin de l'installation
ChangesAssociations=yes
; Meme AppId que la V1 : Windows voit une mise a jour, pas un second logiciel.
AppId={{8E5B2C41-7D3A-4F6B-9A1E-3C7D5F20B914}
AppName={#AppName}
AppVersion={#AppVersion}
AppVerName={#AppName} {#AppVersion}
AppPublisher={#AppPublisher}
AppPublisherURL={#AppURL}
AppSupportURL={#AppURL}
VersionInfoVersion={#AppVersion}
VersionInfoCompany=H2OCONSULTING - FZCO
VersionInfoDescription=Installation d'OptiPC
DefaultDirName={autopf}\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
DisableDirPage=auto
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
OutputDir=..\Setup
OutputBaseFilename=OptiPC-Setup-{#AppVersion}
SetupIconFile=OptiPC.ico
UninstallDisplayIcon={app}\{#AppExe}
UninstallDisplayName={#AppName}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=no
RestartApplications=no
; Signature SSL.com par Inno Setup lui-meme (/DSign + /Ssslcom=... sur la ligne de commande ISCC)
#ifdef Sign
SignTool=sslcom
SignedUninstaller=yes
#endif

[Languages]
Name: "french"; MessagesFile: "compiler:Languages\French.isl"

[Tasks]
Name: "desktopicon"; Description: "Créer un raccourci sur le Bureau"; GroupDescription: "Raccourcis :"
; Cross-promo opt-in : propose (sans jamais imposer) les autres logiciels gratuits SecureeTech.
; Cases DÉCOCHÉES par défaut (Flags: unchecked). En installation silencieuse (mises à jour
; automatiques d'OptiPC), elles restent décochées, donc rien n'est téléchargé ni installé.
Name: "installpdf"; Description: "Installer aussi SecureeTech PDF — lire, modifier et signer vos PDF (gratuit)"; GroupDescription: "Autres outils gratuits SecureeTech (facultatif) :"; Flags: unchecked; Check: SansPdf
Name: "installrecovery"; Description: "Installer aussi SecureeTech Recovery — retrouver des fichiers supprimés (gratuit)"; GroupDescription: "Autres outils gratuits SecureeTech (facultatif) :"; Flags: unchecked; Check: SansRecovery
Name: "installagent"; Description: "Installer aussi l'Agent virtuel — trouver les pannes et vous guider (gratuit)"; GroupDescription: "Autres outils gratuits SecureeTech (facultatif) :"; Flags: unchecked; Check: SansAgent

[Dirs]
; Dates des messages « autres logiciels », communes a tous les logiciels SecureeTech : jamais plus d'un message toutes les deux semaines.
Name: "{commonappdata}\SecureeTech\Messages"; Permissions: users-modify

[Files]
Source: "..\build\OptiPC.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\OptiPC.exe.config"; DestDir: "{app}"; Flags: ignoreversion
; Affichage (WebView2, Microsoft) : a cote de l'exe, plus rien n'est extrait au lancement.
Source: "..\build\Microsoft.Web.WebView2.Core.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\Microsoft.Web.WebView2.WinForms.dll"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\WebView2Loader.dll"; DestDir: "{app}"; Flags: ignoreversion
; Lanceur sans droits inscrit dans la cle Run (visible dans Gestionnaire des taches > Demarrage)
Source: "..\build\OptiPCDemarrage.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "OptiPC.ico"; DestDir: "{app}"; Flags: ignoreversion
; Moteur d'affichage de Windows (WebView2) : installe seulement s'il manque.
#ifndef SansWebView2
Source: "MicrosoftEdgeWebview2Setup.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall; Check: NeedsWebView2
#endif

[Registry]
; Demarrage avec Windows pour tous les utilisateurs : le lanceur demarre la tache planifiee « OptiPC ».
Root: HKLM; Subkey: "SOFTWARE\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "OptiPC"; ValueData: """{app}\OptiPCDemarrage.exe"""; Flags: uninsdeletevalue
; Clic droit de l'Explorateur sur un fichier ou un dossier : « Suppression forcée avec OptiPC ».
; Passe par le lanceur sans droits : OptiPC s'ouvre et demande confirmation avant de supprimer.
Root: HKLM; Subkey: "SOFTWARE\Classes\*\shell\OptiPCSuppressionForcee"; ValueType: string; ValueName: ""; ValueData: "Suppression forcée avec OptiPC"; Flags: uninsdeletekey
Root: HKLM; Subkey: "SOFTWARE\Classes\*\shell\OptiPCSuppressionForcee"; ValueType: string; ValueName: "Icon"; ValueData: """{app}\{#AppExe}"""
Root: HKLM; Subkey: "SOFTWARE\Classes\*\shell\OptiPCSuppressionForcee\command"; ValueType: string; ValueName: ""; ValueData: """{app}\OptiPCDemarrage.exe"" -SupprimerDeForce ""%1"""
Root: HKLM; Subkey: "SOFTWARE\Classes\Directory\shell\OptiPCSuppressionForcee"; ValueType: string; ValueName: ""; ValueData: "Suppression forcée avec OptiPC"; Flags: uninsdeletekey
Root: HKLM; Subkey: "SOFTWARE\Classes\Directory\shell\OptiPCSuppressionForcee"; ValueType: string; ValueName: "Icon"; ValueData: """{app}\{#AppExe}"""
Root: HKLM; Subkey: "SOFTWARE\Classes\Directory\shell\OptiPCSuppressionForcee\command"; ValueType: string; ValueName: ""; ValueData: """{app}\OptiPCDemarrage.exe"" -SupprimerDeForce ""%1"""

[InstallDelete]
; Restes de la V1 devenus inutiles
Type: files; Name: "{app}\OptiPC.ps1"
Type: files; Name: "{app}\ui.html"

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\{#AppExe}"
Name: "{group}\Désinstaller {#AppName}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\{#AppExe}"; Tasks: desktopicon

; Le demarrage automatique (tache planifiee "OptiPC" -AuDemarrage) est cree ici, par
; l'installateur qui a deja les droits administrateur, y compris lors des mises a jour
; silencieuses. OptiPC la recree au besoin a chaque lancement (Register-OptiStartup).

[Run]
#ifndef SansWebView2
Filename: "{tmp}\MicrosoftEdgeWebview2Setup.exe"; Parameters: "/silent /install"; StatusMsg: "Installation du moteur d'affichage de Windows…"; Flags: waituntilterminated; Check: NeedsWebView2
#endif
#ifndef SansTache
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -Command ""$a=New-ScheduledTaskAction -Execute '{app}\{#AppExe}' -Argument '-AuDemarrage'; $t=New-ScheduledTaskTrigger -AtLogOn; $s=New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit ([TimeSpan]::Zero); $p=New-ScheduledTaskPrincipal -GroupId 'S-1-5-32-545' -RunLevel Highest; Register-ScheduledTask -TaskName 'OptiPC' -Action $a -Trigger $t -Settings $s -Principal $p -Force"""; StatusMsg: "Lancement automatique au démarrage de Windows…"; Flags: runhidden waituntilterminated
#endif
Filename: "{app}\{#AppExe}"; Description: "Lancer {#AppName}"; Flags: nowait postinstall skipifsilent runascurrentuser
; Mise a jour silencieuse lancee par OptiPC : on le relance automatiquement
Filename: "{app}\{#AppExe}"; Flags: nowait runascurrentuser; Check: WizardSilent

[UninstallRun]
Filename: "{sys}\taskkill.exe"; Parameters: "/F /T /IM {#AppExe}"; Flags: runhidden; RunOnceId: "KillOptiPC"
Filename: "{sys}\taskkill.exe"; Parameters: "/F /IM OptiPCDemarrage.exe"; Flags: runhidden; RunOnceId: "KillLanceur"
Filename: "{sys}\schtasks.exe"; Parameters: "/Delete /TN ""OptiPC"" /F"; Flags: runhidden; RunOnceId: "DelTask"
Filename: "{sys}\reg.exe"; Parameters: "delete ""HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Run"" /v OptiPC /f"; Flags: runhidden; RunOnceId: "DelRun"

[UninstallDelete]
Type: filesandordirs; Name: "{commonappdata}\OptiPC"

[Code]
{ Un logiciel SecureeTech deja present n'est pas propose. }
function Present(const Id: String): Boolean;
begin
  Result := RegKeyExists(HKLM64, 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\' + Id + '_is1') or
            RegKeyExists(HKLM32, 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\' + Id + '_is1');
end;
function SansAgent(): Boolean; begin Result := not Present('{5D0A7C1E-93B4-4E0B-8B1C-6A41F2C7D9A3}'); end;
function SansOptiPC(): Boolean; begin Result := not Present('{8E5B2C41-7D3A-4F6B-9A1E-3C7D5F20B914}'); end;
function SansPdf(): Boolean; begin Result := not Present('{6E2C1B4A-8D3F-4F0B-9C7E-5A1D2E3F4B60}'); end;
function SansRecovery(): Boolean; begin Result := not Present('{B3F5A2C8-61D4-4E7A-9C2B-7D18E0A4F5C3}'); end;

function NeedsWebView2(): Boolean;
var
  V: String;
begin
  Result := True;
  if RegQueryStringValue(HKLM, 'SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}', 'pv', V) and (V <> '') and (V <> '0.0.0.0') then Result := False
  else if RegQueryStringValue(HKCU, 'Software\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}', 'pv', V) and (V <> '') and (V <> '0.0.0.0') then Result := False;
end;

procedure StopOptiPC();
var
  Code: Integer;
begin
  { Fermer OptiPC (V1 ou 2.0) s'il tourne, sinon OptiPC.exe est verrouille }
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /T /IM OptiPC.exe', '', SW_HIDE, ewWaitUntilTerminated, Code);
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM OptiPCDemarrage.exe', '', SW_HIDE, ewWaitUntilTerminated, Code);
  Sleep(1000);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  StopOptiPC();
  Result := '';
end;

{ Si une ancienne version avait ete installee avec un autre identifiant,
  on retire son entree en double dans « Applications installees ».
  Ses fichiers sont deja remplaces : on ne lance PAS son desinstalleur. }
procedure RemoveDuplicateEntries(Root: Integer; const Base: String);
var
  Keys: TArrayOfString;
  I: Integer;
  Name, Mine: String;
begin
  Mine := '{8E5B2C41-7D3A-4F6B-9A1E-3C7D5F20B914}_is1';
  if RegGetSubkeyNames(Root, Base, Keys) then
    for I := 0 to GetArrayLength(Keys) - 1 do
      if (CompareText(Keys[I], Mine) <> 0) and RegQueryStringValue(Root, Base + '\' + Keys[I], 'DisplayName', Name) then
        if (CompareText(Name, 'OptiPC') = 0) or (Pos('OptiPC version', Name) = 1) then
          RegDeleteKeyIncludingSubkeys(Root, Base + '\' + Keys[I]);
end;

{ Cross-promo opt-in : telecharge l'installateur officiel (toujours la derniere
  version, via api.secureetech.com) du logiciel choisi par le client et le lance.
  L'installateur compagnon s'affiche normalement (pas de /SILENT) : le client voit
  ce qui s'installe et peut annuler. En cas d'echec (pas de connexion), on ignore
  sans bloquer l'installation d'OptiPC. }
procedure InstallerCompagnon(const Url, Fichier, Nom: String);
var
  Dest: String;
  Code: Integer;
begin
  Dest := ExpandConstant('{tmp}\' + Fichier);
  try
    DownloadTemporaryFile(Url, Fichier, '', nil);
  except
    Log('OptiPC : telechargement de ' + Nom + ' impossible : ' + GetExceptionMessage);
    Exit;
  end;
  if FileExists(Dest) then
    Exec(Dest, '', '', SW_SHOWNORMAL, ewWaitUntilTerminated, Code);
end;

{ Depuis la 2.4.3, l'Agent virtuel est un logiciel a part. Les clients qui l'avaient recu avec OptiPC (2.4.0 a 2.4.2) le gardent :
  son propre installateur prend la place de l'ancienne copie. Sans Internet, on ne touche a rien : ce sera fait a la mise a jour suivante. }
procedure SeparerAgent();
var
  Code: Integer;
begin
  if not FileExists(ExpandConstant('{app}\AgentVirtuel.exe')) then Exit;
  if SansAgent() then
  begin
    try
      DownloadTemporaryFile('https://api.secureetech.com/v1/agent/download', 'AgentVirtuel-Setup.exe', '', nil);
      Exec(ExpandConstant('{tmp}\AgentVirtuel-Setup.exe'), '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART', '', SW_HIDE, ewWaitUntilTerminated, Code);
    except
      Log('OptiPC : Agent virtuel non separe : ' + GetExceptionMessage);
    end;
  end;
  if SansAgent() then Exit;
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /T /FI "IMAGENAME eq AgentVirtuel.exe" /FI "WINDOWTITLE eq Agent virtuel SecureeTech"', '', SW_HIDE, ewWaitUntilTerminated, Code);
  DeleteFile(ExpandConstant('{app}\AgentVirtuel.exe'));
  DeleteFile(ExpandConstant('{group}\Agent virtuel SecureeTech.lnk'));
  DeleteFile(ExpandConstant('{commondesktop}\Agent virtuel SecureeTech.lnk'));
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    SeparerAgent();
    RemoveDuplicateEntries(HKLM, 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall');
    RemoveDuplicateEntries(HKLM, 'SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall');
    RemoveDuplicateEntries(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Uninstall');
    { Jamais pendant une mise a jour silencieuse d'OptiPC. }
    if not WizardSilent then
    begin
      if WizardIsTaskSelected('installagent') then
        InstallerCompagnon('https://api.secureetech.com/v1/agent/download', 'AgentVirtuel-Setup.exe', 'Agent virtuel');
      if WizardIsTaskSelected('installpdf') then
        InstallerCompagnon('https://api.secureetech.com/v1/pdf/download', 'SecureeTechPDF-Setup.exe', 'SecureeTech PDF');
      if WizardIsTaskSelected('installrecovery') then
        InstallerCompagnon('https://api.secureetech.com/v1/recovery/download', 'SecureeTechRecovery-Setup.exe', 'SecureeTech Recovery');
    end;
  end;
end;
