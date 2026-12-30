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

[Files]
; Affichage (WebView2, Microsoft) : a cote de l'exe, plus rien n'est extrait au lancement.
; Lanceur sans droits inscrit dans la cle Run (visible dans Gestionnaire des taches > Demarrage)
Source: "OptiPC.ico"; DestDir: "{app}"; Flags: ignoreversion
; Moteur d'affichage de Windows (WebView2) : installe seulement s'il manque.

