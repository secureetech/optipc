; Choix « Installation recommandée » / « personnalisée », commun aux installateurs SecureeTech.
; Fichier IDENTIQUE dans optipc, secureetech-pdf et secureetech-recovery : reporter toute modification dans les trois.
; Avant l'inclusion : #define Soi "optipc" (ou pdf, recovery, agent). Après l'installation : appeler InstallerLesAutres().
; Mises à jour silencieuses : aucune question, aucun autre logiciel installé.

[Code]
const
  NB_LOGICIELS = 4;

type
  TLogiciel = record
    Cle, Nom, Role, AppId, Fichier: String;
  end;

var
  Logiciels: array of TLogiciel;
  PageChoix: TWizardPage;
  ChoixTout, ChoixSeul: TNewRadioButton;
  ListeInstallee: TNewStaticText;
  Echecs: String;

procedure Definir(I: Integer; const Cle, Nom, Role, AppId, Fichier: String);
begin
  Logiciels[I].Cle := Cle;
  Logiciels[I].Nom := Nom;
  Logiciels[I].Role := Role;
  Logiciels[I].AppId := AppId;
  Logiciels[I].Fichier := Fichier;
end;

function Present(const Id: String): Boolean;
begin
  Result := RegKeyExists(HKLM64, 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\' + Id + '_is1') or
            RegKeyExists(HKLM32, 'SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\' + Id + '_is1');
end;

{ Un autre logiciel SecureeTech, pas encore sur ce PC. }
function AAjouter(I: Integer): Boolean;
begin
  Result := (Logiciels[I].Cle <> '{#Soi}') and not Present(Logiciels[I].AppId);
end;

function ResteAAjouter(): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to NB_LOGICIELS - 1 do
    if AAjouter(I) then Result := True;
end;

function Recommandee(): Boolean;
begin
  Result := not WizardSilent and ResteAAjouter() and ChoixTout.Checked;
end;

{ Installé par un autre installateur SecureeTech : ne pas s'ouvrir tout seul à la fin. }
function EstCompagnon(): Boolean;
begin
  Result := ExpandConstant('{param:COMPAGNON|0}') = '1';
end;

procedure AfficherChoix(Sender: TObject);
var
  I: Integer;
  T: String;
begin
  T := '';
  for I := 0 to NB_LOGICIELS - 1 do
    if (Logiciels[I].Cle = '{#Soi}') or (ChoixTout.Checked and AAjouter(I)) then
      T := T + Logiciels[I].Nom + ' : ' + Logiciels[I].Role + #13#10;
  ListeInstallee.Caption := T;
  if ChoixTout.Checked then
    WizardForm.NextButton.Caption := SetupMessage(msgButtonInstall)
  else
    WizardForm.NextButton.Caption := SetupMessage(msgButtonNext);
end;

function Texte(const S: String; Gauche, Haut: Integer; Gras: Boolean): TNewStaticText;
begin
  Result := TNewStaticText.Create(PageChoix);
  Result.Parent := PageChoix.Surface;
  Result.Left := ScaleX(Gauche);
  Result.Top := ScaleY(Haut);
  Result.Caption := S;
  if Gras then Result.Font.Style := [fsBold];
end;

function Choix(const S: String; Haut: Integer): TNewRadioButton;
begin
  Result := TNewRadioButton.Create(PageChoix);
  Result.Parent := PageChoix.Surface;
  Result.Top := ScaleY(Haut);
  Result.Width := PageChoix.SurfaceWidth;
  Result.Height := ScaleY(20);
  Result.Caption := S;
  Result.Font.Style := [fsBold];
  Result.OnClick := @AfficherChoix;
end;

<event('InitializeWizard')>
procedure CreerPageChoix();
var
  I: Integer;
  Moi: String;
begin
  SetArrayLength(Logiciels, NB_LOGICIELS);
  Definir(0, 'optipc', 'OptiPC', 'nettoyer et accélérer votre PC', '{8E5B2C41-7D3A-4F6B-9A1E-3C7D5F20B914}', 'OptiPC-Setup.exe');
  Definir(1, 'pdf', 'SecureeTech PDF', 'lire, modifier et signer vos PDF', '{6E2C1B4A-8D3F-4F0B-9C7E-5A1D2E3F4B60}', 'SecureeTechPDF-Setup.exe');
  Definir(2, 'recovery', 'SecureeTech Recovery', 'retrouver des fichiers supprimés', '{B3F5A2C8-61D4-4E7A-9C2B-7D18E0A4F5C3}', 'SecureeTechRecovery-Setup.exe');
  Definir(3, 'agent', 'Agent virtuel', 'trouver les pannes et vous guider', '{5D0A7C1E-93B4-4E0B-8B1C-6A41F2C7D9A3}', 'AgentVirtuel-Setup.exe');

  for I := 0 to NB_LOGICIELS - 1 do
    if Logiciels[I].Cle = '{#Soi}' then Moi := Logiciels[I].Nom;

  PageChoix := CreateCustomPage(wpWelcome, 'Choisissez votre installation', 'Vous pouvez installer tous les logiciels gratuits SecureeTech, ou seulement ' + Moi + '.');
  ChoixTout := Choix('Installation recommandée', 0);
  Texte(Moi + ' et les autres logiciels gratuits SecureeTech', 18, 21, False);
  ChoixSeul := Choix('Installation personnalisée', 50);
  Texte(Moi + ' seulement', 18, 71, False);
  Texte('Sera installé sur votre PC :', 0, 108, True);
  ListeInstallee := Texte('', 0, 130, False);
  ListeInstallee.AutoSize := False;
  ListeInstallee.Width := PageChoix.SurfaceWidth;
  ListeInstallee.Height := ScaleY(80);
  ChoixTout.Checked := True;
end;

<event('ShouldSkipPage')>
function SauterPage(PageID: Integer): Boolean;
begin
  if PageID = PageChoix.ID then
    Result := WizardSilent or not ResteAAjouter()
  else
    Result := Recommandee() and ((PageID = wpSelectDir) or (PageID = wpSelectTasks) or (PageID = wpReady));
end;

<event('CurPageChanged')>
procedure PageAffichee(PageID: Integer);
begin
  if PageID = PageChoix.ID then AfficherChoix(nil);
  if (PageID = wpFinished) and (Echecs <> '') then
    WizardForm.FinishedLabel.Caption := WizardForm.FinishedLabel.Caption + #13#10#13#10 +
      'Non installé (vérifiez la connexion Internet) : ' + Echecs + '.';
end;

function Telechargement(const Url, Fichier: String; const Fait, Total: Int64): Boolean;
begin
  if Total > 0 then
  begin
    WizardForm.ProgressGauge.Max := 1000;
    WizardForm.ProgressGauge.Position := Fait * 1000 div Total;
  end;
  Result := True;
end;

{ Installe les autres logiciels à la suite, sans ouvrir leur fenêtre. Un échec ne bloque pas les suivants. }
procedure InstallerLesAutres();
var
  I, Code: Integer;
  Ok: Boolean;
begin
  if not Recommandee() then Exit;
  for I := 0 to NB_LOGICIELS - 1 do
    if AAjouter(I) then
    begin
      Ok := False;
      WizardForm.FilenameLabel.Caption := '';
      try
        WizardForm.StatusLabel.Caption := 'Téléchargement de ' + Logiciels[I].Nom + '…';
        DownloadTemporaryFile('https://api.secureetech.com/v1/' + Logiciels[I].Cle + '/download', Logiciels[I].Fichier, '', @Telechargement);
        WizardForm.StatusLabel.Caption := 'Installation de ' + Logiciels[I].Nom + '…';
        Ok := Exec(ExpandConstant('{tmp}\') + Logiciels[I].Fichier, '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /COMPAGNON=1', '', SW_HIDE, ewWaitUntilTerminated, Code) and (Code = 0);
      except
        Log(Logiciels[I].Nom + ' : ' + GetExceptionMessage);
      end;
      if not Ok then
      begin
        if Echecs <> '' then Echecs := Echecs + ', ';
        Echecs := Echecs + Logiciels[I].Nom;
      end;
    end;
end;
