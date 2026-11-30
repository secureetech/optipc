; ============================================================
;  OptiPC 2.x - Installateur Inno Setup pour WINDOWS 7 SP1 64 bits (SecureeTech)
;  Installe d'abord ce qui manque a Windows 7 : .NET Framework 4.8, PowerShell 5.1 (WMF 5.1)
;  et le moteur d'affichage WebView2 (version 109, la derniere pour Windows 7).
;  Compile par le workflow « Installateur Windows 7 » (branche win7), non signe.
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
MinVersion=6.1sp1
OutputDir=..\Setup
OutputBaseFilename=OptiPC-Setup-{#AppVersion}-Windows7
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

[Files]
Source: "..\build\OptiPC.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\build\OptiPC.exe.config"; DestDir: "{app}"; Flags: ignoreversion
; Lanceur sans droits inscrit dans la cle Run (visible dans Gestionnaire des taches > Demarrage)
Source: "..\build\OptiPCDemarrage.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "OptiPC.ico"; DestDir: "{app}"; Flags: ignoreversion; AfterInstall: EcrireTache
; Moteur d'affichage de Windows (WebView2) : installe seulement s'il manque.
Source: "MicrosoftEdgeWebview2Setup.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall; Check: NeedsWebView2
; Ce qui manque a un Windows 7 : extrait et installe avant OptiPC (voir PrepareToInstall).
Source: "prereq\ndp48-x86-x64-allos-enu.exe"; Flags: dontcopy
Source: "prereq\Win7AndW2K8R2-KB3191566-x64.msu"; Flags: dontcopy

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
Filename: "{tmp}\MicrosoftEdgeWebview2Setup.exe"; Parameters: "/silent /install"; StatusMsg: "Installation du moteur d'affichage de Windows…"; Flags: waituntilterminated; Check: NeedsWebView2
Filename: "{sys}\schtasks.exe"; Parameters: "/Create /TN ""OptiPC"" /XML ""{app}\OptiPC-tache.xml"" /F"; StatusMsg: "Lancement automatique au démarrage de Windows…"; Flags: runhidden waituntilterminated
Filename: "{app}\{#AppExe}"; Description: "Lancer {#AppName}"; Flags: nowait postinstall skipifsilent runascurrentuser; Check: PasDeRedemarrage
; Mise a jour silencieuse lancee par OptiPC : on le relance automatiquement
Filename: "{app}\{#AppExe}"; Flags: nowait runascurrentuser; Check: SilencieuxSansRedemarrage

[UninstallRun]
Filename: "{sys}\taskkill.exe"; Parameters: "/F /T /IM {#AppExe}"; Flags: runhidden; RunOnceId: "KillOptiPC"
Filename: "{sys}\taskkill.exe"; Parameters: "/F /IM OptiPCDemarrage.exe"; Flags: runhidden; RunOnceId: "KillLanceur"
Filename: "{sys}\schtasks.exe"; Parameters: "/Delete /TN ""OptiPC"" /F"; Flags: runhidden; RunOnceId: "DelTask"
Filename: "{sys}\reg.exe"; Parameters: "delete ""HKCU\SOFTWARE\Microsoft\Windows\CurrentVersion\Run"" /v OptiPC /f"; Flags: runhidden; RunOnceId: "DelRun"

[UninstallDelete]
Type: files; Name: "{app}\OptiPC-tache.xml"
Type: filesandordirs; Name: "{commonappdata}\OptiPC"

[Code]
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

var
  RedemarrageRequis: Boolean;

{ Definition de la tache planifiee « OptiPC » (ouverture de session de tout membre du groupe
  Utilisateurs, droits eleves) : sous Windows 7 elle est creee par schtasks a partir de ce fichier. }
procedure EcrireTache();
var
  X: AnsiString;
begin
  X := '<?xml version="1.0"?>' + #13#10 +
       '<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">' + #13#10 +
       '<Triggers><LogonTrigger><Enabled>true</Enabled></LogonTrigger></Triggers>' + #13#10 +
       '<Principals><Principal id="Author"><GroupId>S-1-5-32-545</GroupId><RunLevel>HighestAvailable</RunLevel></Principal></Principals>' + #13#10 +
       '<Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>' +
       '<StopIfGoingOnBatteries>false</StopIfGoingOnBatteries><StartWhenAvailable>true</StartWhenAvailable>' +
       '<ExecutionTimeLimit>PT0S</ExecutionTimeLimit><Enabled>true</Enabled></Settings>' + #13#10 +
       '<Actions Context="Author"><Exec><Command>' + ExpandConstant('{app}\OptiPC.exe') + '</Command><Arguments>-AuDemarrage</Arguments></Exec></Actions>' + #13#10 +
       '</Task>' + #13#10;
  SaveStringToFile(ExpandConstant('{app}\OptiPC-tache.xml'), X, False);
end;

function PasDeRedemarrage(): Boolean;
begin
  Result := not RedemarrageRequis;
end;

function SilencieuxSansRedemarrage(): Boolean;
begin
  Result := WizardSilent and not RedemarrageRequis;
end;

function NeedRestart(): Boolean;
begin
  Result := RedemarrageRequis;
end;

function DotNet48Present(): Boolean;
var
  Release: Cardinal;
begin
  Result := RegQueryDWordValue(HKLM, 'SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full', 'Release', Release) and (Release >= 528040);
end;

function PowerShell51Present(): Boolean;
var
  V: String;
begin
  Result := RegQueryStringValue(HKLM, 'SOFTWARE\Microsoft\PowerShell\3\PowerShellEngine', 'PowerShellVersion', V) and (Length(V) > 0) and (StrToIntDef(Copy(V, 1, 1), 0) >= 5);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Code: Integer;
begin
  Result := '';
  StopOptiPC();

  if not DotNet48Present() then
  begin
    WizardForm.StatusLabel.Caption := 'Installation de Microsoft .NET Framework 4.8 (quelques minutes)…';
    ExtractTemporaryFile('ndp48-x86-x64-allos-enu.exe');
    if not Exec(ExpandConstant('{tmp}\ndp48-x86-x64-allos-enu.exe'), '/q /norestart', '', SW_SHOW, ewWaitUntilTerminated, Code) then
    begin
      Result := 'Impossible de lancer l''installation de .NET Framework 4.8.';
      exit;
    end;
    if (Code = 3010) or (Code = 1641) then RedemarrageRequis := True
    else if Code <> 0 then
    begin
      Result := 'L''installation de .NET Framework 4.8 a échoué (code ' + IntToStr(Code) + '). Installez les mises à jour de Windows 7 (Service Pack 1), puis relancez cette installation.';
      exit;
    end;
  end;

  if not PowerShell51Present() then
  begin
    WizardForm.StatusLabel.Caption := 'Installation de Windows PowerShell 5.1 (quelques minutes)…';
    ExtractTemporaryFile('Win7AndW2K8R2-KB3191566-x64.msu');
    if not Exec(ExpandConstant('{sys}\wusa.exe'), '"' + ExpandConstant('{tmp}\Win7AndW2K8R2-KB3191566-x64.msu') + '" /quiet /norestart', '', SW_SHOW, ewWaitUntilTerminated, Code) then
    begin
      Result := 'Impossible de lancer l''installation de PowerShell 5.1.';
      exit;
    end;
    { 3010 = installe, redemarrage requis ; 2359302 = deja installe }
    if (Code = 3010) or (Code = 0) then RedemarrageRequis := True
    else if Code <> 2359302 then
    begin
      Result := 'L''installation de PowerShell 5.1 a échoué (code ' + IntToStr(Code) + '). Vérifiez que le service Windows Update est activé, puis relancez cette installation.';
      exit;
    end;
  end;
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

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    RemoveDuplicateEntries(HKLM, 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall');
    RemoveDuplicateEntries(HKLM, 'SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall');
    RemoveDuplicateEntries(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Uninstall');
  end;
end;
