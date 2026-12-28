# ===== Outlook, Thunderbird, Word et Excel : ce qui plante, ce qui bloque, et la remise en état complète.
$global:OFF='HKCU:\Software\Microsoft\Office\16.0'
function App-Chemin([string]$x){ $p=Reg-Lire "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\$x" '(default)'; if($p){ $p=$p.Trim('"'); if(Test-Path $p){ $p } } }
function Pannes([string]$exe){ @(Get-WinEvent -FilterHashtable @{LogName='Application';ProviderName='Application Error','Application Hang';StartTime=(Get-Date).AddDays(-14)} -MaxEvents 400 -EA SilentlyContinue|Where-Object{ [string]$_.Properties[0].Value -eq $exe }).Count }
# Ferme un logiciel proprement. Ceux qui tournent sans fenêtre, ou qui ne répondent plus, sont arrêtés. $false si le client doit fermer lui-même.
function App-Fermer([string]$n){
    foreach($x in @(Get-Process $n -EA SilentlyContinue)){ if($x.MainWindowHandle -ne 0 -and $x.Responding){ [void]$x.CloseMainWindow() } }
    for($k=0;$k -lt 10 -and (Get-Process $n -EA SilentlyContinue|Where-Object{ $_.MainWindowHandle -ne 0 -and $_.Responding });$k++){ Start-Sleep 1 }
    foreach($x in @(Get-Process $n -EA SilentlyContinue)){ if($x.MainWindowHandle -eq 0 -or -not $x.Responding){ $x|Stop-Process -Force -EA SilentlyContinue } }; Start-Sleep 1
    -not (Get-Process $n -EA SilentlyContinue)
}
function App-Fantome([string]$n){ $p=@(Get-Process $n -EA SilentlyContinue|Where-Object{ ((Get-Date)-$_.StartTime).TotalMinutes -gt 1 }); if(-not $p.Count){ return '' }; if(-not @($p|Where-Object{ $_.MainWindowHandle -ne 0 }).Count){ 'cache' } elseif(@($p|Where-Object{ $_.MainWindowHandle -ne 0 -and -not $_.Responding }).Count){ 'bloque' } else { '' } }
function App-Rouvrir([string]$exe,[string]$n,[string]$arg=''){ try{ if($arg){ Start-Process $exe $arg }else{ Start-Process $exe } }catch{ return $false }; for($k=0;$k -lt 25;$k++){ Start-Sleep 2; if(@(Get-Process $n -EA SilentlyContinue|Where-Object{ $_.MainWindowHandle -ne 0 -and $_.Responding }).Count){ return $true } }; $false }

# ── modules ajoutés (LoadBehavior 3 → 2) : on peut les rallumer dans le logiciel ──
function Modules([string]$app){ foreach($h in 'HKCU:\Software','HKLM:\SOFTWARE','HKLM:\SOFTWARE\WOW6432Node'){ foreach($k in @(Get-ChildItem "$h\Microsoft\Office\$app\Addins" -EA SilentlyContinue)){ if((Reg-Lire $k.PSPath 'LoadBehavior') -eq 3){ $n=[string](Reg-Lire $k.PSPath 'FriendlyName'); if(-not $n){ $n=$k.PSChildName }; if("$n $($k.PSChildName)" -notmatch 'Microsoft|OneNote|Teams|Skype|UCAddin|ColleagueImport|OscAddin'){ @{nom=$n;p=$k.PSPath;admin=($h -like 'HKLM*')} } } } } }
function Modules-Couper([string]$app,[bool]$admin){ $l=@(Modules $app|Where-Object{ $_.admin -eq $admin }); foreach($m in $l){ Set-ItemProperty -LiteralPath $m.p LoadBehavior 2 -EA SilentlyContinue }; @($l|ForEach-Object{ $_.nom }) }

# ── comptes d'Outlook, lus dans son profil (jamais les mots de passe) ──
function Outl-Texte($v){ if($v -is [byte[]]){ [Text.Encoding]::Unicode.GetString($v).TrimEnd([char]0) } else { [string]$v } }
function Outl-Comptes {
    $n=[string](Reg-Lire "$($global:OFF)\Outlook" 'DefaultProfile'); if(-not $n){ $n=[string]@(Get-ChildItem "$($global:OFF)\Outlook\Profiles" -EA SilentlyContinue|ForEach-Object{ $_.PSChildName })[0] }; if(-not $n){ return }
    foreach($k in @(Get-ChildItem "$($global:OFF)\Outlook\Profiles\$n\9375CFF0413111d3B88A00104B2A6676" -EA SilentlyContinue)){ $g=@{}; foreach($v in $k.GetValueNames()){ $g[$v]=$k.GetValue($v) }
        $im=Outl-Texte $g['IMAP Server']; $po=Outl-Texte $g['POP3 Server']; if(-not $im -and -not $po){ continue }; $u=Outl-Texte $g['Email']; $t=if($im){'IMAP'}else{'POP3'}
        @{k=$k.PSPath;u=$u;fai=(Tb-Fai $u);type=$t;h=$(if($im){$im}else{$po});port=$(if($g["$t Port"]){[int]$g["$t Port"]}elseif($im){143}else{110});s=(Outl-Texte $g['SMTP Server']);sp=$(if($g['SMTP Port']){[int]$g['SMTP Port']}else{25})} }
}
function Outl-Ecrire($k,$n,[string]$v){ $a=(Get-Item -LiteralPath $k).GetValue($n); if($a -is [byte[]]){ New-ItemProperty -LiteralPath $k -Name $n -Value ([Text.Encoding]::Unicode.GetBytes($v+[char]0)) -PropertyType Binary -Force|Out-Null } else { New-ItemProperty -LiteralPath $k -Name $n -Value $v -PropertyType String -Force|Out-Null } }
# Remet les réglages officiels, seulement là où le serveur ne répond pas et où l'officiel répond.
function Outl-Serveurs([string]$quoi){
    $w=@(); foreach($c in @(Outl-Comptes)){ if(-not $c.fai){ continue }; $f=$global:FAIS[$c.fai]
        if($quoi -ne 'sor' -and -not (Tcp $c.h $c.port 4000)){ $h=if($c.type -eq 'IMAP'){$f.i}else{$f.p}; $p=if($c.type -eq 'IMAP'){993}else{995}; if($h -and (Tcp $h $p 4000)){ $w+=@{c=$c;h=$h;p=$p;t=$c.type} } }
        if($quoi -ne 'ent' -and $c.s -and -not (Tcp $c.s $c.sp 4000) -and (Tcp $f.s $f.sp 4000)){ $w+=@{c=$c;h=$f.s;p=$f.sp;t='SMTP';ss=$f.ss} } }
    if(-not $w.Count){ return 0 }
    [IO.Directory]::CreateDirectory($global:DOS)|Out-Null; [void](Executer 'reg.exe' ('export "HKCU\Software\Microsoft\Office\16.0\Outlook\Profiles" "'+$global:DOS+'\outlook-profil.reg" /y'))
    foreach($x in $w){ $k=$x.c.k; Outl-Ecrire $k "$($x.t) Server" $x.h; Set-ItemProperty -LiteralPath $k "$($x.t) Port" $x.p -Type DWord; if($x.t -eq 'SMTP'){ Set-ItemProperty -LiteralPath $k 'SMTP Secure Connection' $(if($x.ss -eq 3){1}else{2}) -Type DWord; Set-ItemProperty -LiteralPath $k 'SMTP Use SSL' ([int]($x.ss -eq 3)) -Type DWord; Set-ItemProperty -LiteralPath $k 'SMTP Use Auth' 1 -Type DWord } else { Set-ItemProperty -LiteralPath $k "$($x.t) Use SSL" 1 -Type DWord } }
    $w.Count
}
# Vide le dossier caché des pièces jointes ouvertes : plein, il empêche d'ouvrir les suivantes.
function Outl-Pieces { $d=[string](Reg-Lire "$($global:OFF)\Outlook\Security" 'OutlookSecureTempFolder'); if(-not $d -or $d -notmatch 'Content\.Outlook' -or -not (Test-Path -LiteralPath $d)){ return 0 }; $n=0; foreach($f in @(Get-ChildItem -LiteralPath $d -File -Force -EA SilentlyContinue|Where-Object{ $_.LastWriteTime -lt (Get-Date).AddHours(-12) })){ try{ Remove-Item -LiteralPath $f.FullName -Force -EA Stop; $n++ }catch{} }; $n }
function Outl-Fichiers { @(Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Outlook","$([Environment]::GetFolderPath('MyDocuments'))\Outlook Files","$([Environment]::GetFolderPath('MyDocuments'))\Fichiers Outlook" -File -EA SilentlyContinue|Where-Object{ $_.Extension -in '.pst','.ost' -and $_.Length -gt 300KB }|Sort-Object LastWriteTime -Descending) }
function Outl-Scan {
    $o=App-Chemin 'OUTLOOK.EXE'; if(-not $o){ return Rep $false 'Je ne trouve pas Outlook sur cet ordinateur.' }; $s=Join-Path (Split-Path $o) 'SCANPST.EXE'; if(-not (Test-Path $s)){ return Rep $false "L'outil de réparation de Microsoft manque. Essayez la réparation d'Office." }
    if(-not (App-Fermer 'OUTLOOK')){ return Rep $false 'Fermez Outlook, puis recommencez.' }
    $l=@(Outl-Fichiers|Where-Object{ $_.LastWriteTime -gt (Get-Date).AddDays(-30) }|Select-Object -First 3); if(-not $l.Count){ return Rep $false 'Je ne trouve pas le fichier des mails d''Outlook.' }
    $v=[version]'0.0'; try{ $v=[version](Get-Item $s).VersionInfo.FileVersion }catch{}; $n=0
    foreach($f in $l){ if((New-Object IO.DriveInfo $f.FullName.Substring(0,1)).AvailableFreeSpace -lt $f.Length*1.3){ return Rep $false 'Il n''y a pas assez de place sur le disque pour réparer sans risque. Libérez de la place d''abord.' }
        if($v -lt [version]'16.0.10325.0'){ Start-Process $s ('"'+$f.FullName+'"'); $x=Rep $true "L'outil de Microsoft est ouvert sur votre fichier. Cliquez sur Démarrer, puis sur Réparer. Gardez la case de sauvegarde cochée."; $x.vu=$true; return $x }
        $p=Start-Process $s "-file `"$($f.FullName)`" -silent -force -rescan 5 -backupfile `"$($f.FullName).agent.bak`" -log none" -PassThru -WindowStyle Hidden; if($p.WaitForExit(5400000)){ $n++ } else { try{ $p.Kill() }catch{}; return Rep $false 'La réparation du fichier dure trop longtemps. Je l''ai arrêtée, vos mails n''ont pas bougé.' } }
    $x=Rep (App-Rouvrir $o 'OUTLOOK') "$n fichier$(if($n -gt 1){'s vérifiés et réparés'}else{' vérifié et réparé'}). Outlook est rouvert."; $x.vu=$true; $x
}

# ── nouvel Outlook (l'application blanche et bleue de Windows 11) ──
function Olk-Ici { Test-Path "$env:LOCALAPPDATA\Microsoft\Olk" }
function Olk-Neuf {
    Get-Process olk -EA SilentlyContinue|Stop-Process -Force -EA SilentlyContinue; Start-Sleep 2
    foreach($d in 'Cache','Code Cache','GPUCache','Service Worker\CacheStorage','Service Worker\ScriptCache'){ $x="$env:LOCALAPPDATA\Microsoft\Olk\EBWebView\Default\$d"; if(Test-Path $x){ Remove-Item $x -Recurse -Force -EA SilentlyContinue } }
    $a=@(Get-StartApps -EA SilentlyContinue|Where-Object{ $_.AppID -match 'Microsoft\.OutlookForWindows' })[0]; if(-not $a){ return Rep $false 'Rouvrez Outlook avec son icône.' }
    Start-Process explorer.exe "shell:AppsFolder\$($a.AppID)"; for($k=0;$k -lt 15;$k++){ Start-Sleep 2; if(@(Get-Process olk -EA SilentlyContinue|Where-Object{ $_.MainWindowHandle -ne 0 }).Count){ return Rep $true 'Outlook est remis à neuf et rouvert. Vos comptes sont toujours là.' } }; Rep $false 'Rouvrez Outlook avec son icône.'
}

# ── Thunderbird : connexion moderne (la page de Google, de Microsoft ou de Yahoo) au lieu du mot de passe refusé ──
function Tb-Ancienne($d,[string]$fais){ $p=Tb-Prefs $d; $x=Tb-Comptes $d; @(@($x.compte)+@($x.envoi)|Where-Object{ $_.fai -and $_.fai -match "^($fais)$" -and [string]$p["$($_.n).authMethod"] -ne '10' }) }
function Tb-Moderne([string]$fais){ $l=@(Tb-Ancienne (Tb-Profil) $fais); if(-not $l.Count){ return Rep $false 'La connexion moderne est déjà réglée, ou votre fournisseur ne la propose pas. Vérifiez le mot de passe sur son site.' }; $v=@{}; foreach($c in $l){ $v["$($c.n).authMethod"]=10 }; $r=Tb-Ecrire $v; if($r.ok){ $r.dit='C''est réglé. Thunderbird va ouvrir une page de connexion : tapez votre adresse et votre mot de passe habituels, puis acceptez.' }; $r }

# ── remise en état complète de la messagerie ──
function Courrier-Fond([string]$app){
    $f=@()
    if($app -eq 'tb'){
        $d=Tb-Profil; if(-not $d){ return Rep $false 'Je ne trouve pas Thunderbird.' }; if(-not (App-Fermer 'thunderbird')){ return Rep $false 'Fermez Thunderbird, puis recommencez.' }; Copy-Item (Join-Path $d 'prefs.js') (Join-Path $d 'prefs.js.agent') -Force
        foreach($q in 'ent','sor'){ $x=Tb-Comptes $d; $m=@($(if($q -eq 'ent'){$x.compte}else{$x.envoi})|Where-Object{ $_.h -and -not (Tcp $_.h $_.port 4000) }); if($m.Count){ $r=Tb-Serveurs $q; if($r.ok){ $f+=if($q -eq 'ent'){'le serveur qui reçoit'}else{'le serveur qui envoie'} }; [void](App-Fermer 'thunderbird') } }
        if(@(Tb-Ancienne $d 'microsoft').Count){ [void](Tb-Moderne 'microsoft'); [void](App-Fermer 'thunderbird'); $f+='la connexion à votre compte' }
        $r=Tb-Ecrire @{'network.online'=$true;'offline.startup_state'=2}; [void](App-Fermer 'thunderbird')
        foreach($x in 'global-messages-db.sqlite','parent.lock'){ $y=Join-Path $d $x; if(Test-Path $y){ if($x -eq 'parent.lock'){ Remove-Item $y -Force -EA SilentlyContinue }else{ Move-Item $y "$y.agent" -Force -EA SilentlyContinue } } }; $f+="l'index de recherche"
        $n=0; foreach($x in @(Get-ChildItem (Join-Path $d 'ImapMail'),(Join-Path $d 'Mail') -Recurse -Filter 'INBOX.msf' -EA SilentlyContinue)){ Remove-Item -LiteralPath $x.FullName -Force -EA SilentlyContinue; $n++ }; if($n){ $f+='la liste des mails reçus' }
        $c=Join-Path ($d -replace [regex]::Escape($env:APPDATA),$env:LOCALAPPDATA) 'startupCache'; if(Test-Path $c){ Remove-Item $c -Recurse -Force -EA SilentlyContinue }
        $ok=App-Rouvrir 'thunderbird.exe' 'thunderbird'; return Rep $ok $(if($ok){"J'ai remis à neuf : $($f -join ', '). Thunderbird est rouvert. Attendez deux minutes, puis regardez si vos mails arrivent."}else{'Thunderbird est remis à neuf, mais il ne se rouvre pas tout seul. Essayez avec son icône.'})
    }
    if($app -eq 'on'){ return Olk-Neuf }
    $o=App-Chemin 'OUTLOOK.EXE'; if(-not $o){ if(Olk-Ici){ return Olk-Neuf }; return Rep $false 'Je ne trouve ni Outlook ni Thunderbird sur cet ordinateur.' }
    if(-not (App-Fermer 'OUTLOOK')){ return Rep $false 'Enregistrez votre mail en cours et fermez Outlook, puis recommencez.' }
    $m=@(Modules-Couper 'Outlook' $false); if($m.Count){ $f+="les modules ajoutés ($($m -join ', '))" }
    if(Outl-Pieces){ $f+='les pièces jointes temporaires' }; if((Web-Repond) -and (Outl-Serveurs '')){ $f+='les réglages du serveur' }
    foreach($k in 'StartupItems','CrashingAddinList'){ Remove-Item "$($global:OFF)\Outlook\Resiliency\$k" -Recurse -Force -EA SilentlyContinue }; $f+='l''affichage'
    if(-not (App-Rouvrir $o 'OUTLOOK' '/resetnavpane')){ return Rep $false "J'ai remis à neuf : $($f -join ', '). Mais Outlook ne s'ouvre pas encore. Essayez la réparation du fichier des mails." }
    $x=$null; for($k=0;$k -lt 10 -and -not $x;$k++){ $x=Outlook-Ouvert; if(-not $x){ Start-Sleep 2 } }; if($x){ try{ if($x.Session.Offline){ $x.ActiveExplorer().CommandBars.ExecuteMso('ToggleOnline'); Start-Sleep 3 }; $x.Session.SendAndReceive($false) }catch{} }
    Rep $true "J'ai remis à neuf : $($f -join ', '). Outlook est rouvert. Regardez si vos mails arrivent."
}

# ── contrôles ajoutés ──
$global:LIREMAIL=$global:LIRE.mail
$global:LIRE.mail={ param($q)
    $r=& $global:LIREMAIL $q; $vu=[Collections.ArrayList]@($r.vu); $ko=[Collections.ArrayList]@($r.ko|Where-Object{ $_ }); $txt=$r.txt
    if(-not $r.mailapp -and (Olk-Ici)){ $r.mailapp='on' }
    if($r.mailapp -eq 'oc'){
        [void]$vu.Add('m_fant'); $z=App-Fantome 'OUTLOOK'; if($z){ [void]$ko.Add('m_fant'); if($z -eq 'bloque'){ $txt.m_fant=@{t='Outlook est bloqué';d='Sa fenêtre ne répond plus.'} } }
        $c=@(Outl-Comptes); if($c.Count){ $r.mailfai=$c[0].fai; if(Web-Repond){ [void]$vu.Add('m_ent'); [void]$vu.Add('m_sor')
            $m=@($c|Where-Object{ -not (Tcp $_.h $_.port 4000) })[0]; if($m){ [void]$ko.Add('m_ent'); $txt.m_ent=@{t='Le serveur qui reçoit vos mails ne répond pas';d="Outlook cherche $($m.h), port $($m.port), pour $($m.u)."} }
            $m=@($c|Where-Object{ $_.s -and -not (Tcp $_.s $_.sp 4000) })[0]; if($m){ [void]$ko.Add('m_sor'); $txt.m_sor=@{t='Le serveur qui envoie vos mails ne répond pas';d="Outlook cherche $($m.s), port $($m.sp)."} } } }
        $n=Pannes 'OUTLOOK.EXE'; $a=@(Modules 'Outlook'); [void]$vu.Add('m_compl'); [void]$vu.Add('m_ost'); if($n -ge 2){ if($a.Count){ [void]$ko.Add('m_compl'); $txt.m_compl=@{d="Outlook a planté $n fois en deux semaines. Module$(if($a.Count -gt 1){'s'}) : $((@($a)|ForEach-Object{ $_.nom }) -join ', ')."} } else { [void]$ko.Add('m_ost'); $txt.m_ost=@{t='Outlook plante souvent';d="$n arrêts en deux semaines. Son fichier de mails est la cause la plus fréquente."} } }
        $g=@(Outl-Fichiers|Where-Object{ $_.Length -gt 45GB })[0]; if($g){ [void]$vu.Add('m_plein'); [void]$ko.Add('m_plein'); $txt.m_plein=@{t="Le fichier de vos mails est presque plein : $([int]($g.Length/1GB)) gigas";d='Outlook s''arrête à 50 gigas. Il faut supprimer ou ranger de vieux mails.'} }
    }
    if($r.mailapp -eq 'tb'){ $d=Tb-Profil; [void]$vu.Add('t_mod'); $a=@(Tb-Ancienne $d 'microsoft'); if($a.Count){ [void]$ko.Add('t_mod') } }
    $r.vu=@($vu); $r.ko=@($ko); $r
}
$global:LIREWORD=$global:LIRE.word
$global:LIRE.word={ param($q)
    $r=& $global:LIREWORD $q; if($r.ko -contains 'w_inst'){ return $r }; $vu=[Collections.ArrayList]@($r.vu); $ko=[Collections.ArrayList]@($r.ko|Where-Object{ $_ })
    [void]$vu.Add('w_fant'); foreach($n in 'WINWORD','EXCEL','POWERPNT'){ $z=App-Fantome $n; if($z -and $ko -notcontains 'w_fant'){ [void]$ko.Add('w_fant'); $b=@{WINWORD='Word';EXCEL='Excel';POWERPNT='PowerPoint'}[$n]; $r.txt.w_fant=if($z -eq 'cache'){@{t="$b tourne sans fenêtre";d='Il est resté ouvert, caché. Il bloque vos documents.'}}else{@{t="$b est bloqué";d='Sa fenêtre ne répond plus.'}} } }
    if(-not @(Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Office\Licenses" -Recurse -File -EA SilentlyContinue).Count){ $l=@(Get-CimInstance SoftwareLicensingProduct -Filter "ApplicationID='0ff1ce15-a989-479d-af46-f275c6370663' and PartialProductKey is not null" -EA SilentlyContinue); if($l.Count){ [void]$vu.Add('w_act'); if(-not @($l|Where-Object{ $_.LicenseStatus -eq 1 }).Count){ [void]$ko.Add('w_act') } } }
    $r.vu=@($vu); $r.ko=@($ko); $r
}
$global:REP.m_fant=@{u={ $o=App-Chemin 'OUTLOOK.EXE'; Get-Process OUTLOOK -EA SilentlyContinue|Where-Object{ $_.MainWindowHandle -eq 0 -or -not $_.Responding }|Stop-Process -Force; Start-Sleep 2; $ok=App-Rouvrir $o 'OUTLOOK'; Rep $ok $(if($ok){'Outlook est rouvert.'}else{'Outlook ne se rouvre pas. Essayez la réparation complète.'}) }}
foreach($q in 'ent','sor'){ $global:REP["m_$q"]=@{u=[scriptblock]::Create("if(-not (App-Fermer 'OUTLOOK')){ return Rep `$false 'Fermez Outlook, puis recommencez.' }; `$n=Outl-Serveurs '$q'; [void](App-Rouvrir (App-Chemin 'OUTLOOK.EXE') 'OUTLOOK'); if(`$n){ Rep `$true 'Les réglages officiels sont remis. Outlook peut vous redemander votre mot de passe : c''est normal.' }else{ Rep `$false 'Je ne connais pas les réglages officiels de cette adresse, ou le fournisseur est en panne en ce moment.' }")} }
$global:REP.m_compl=@{u={ if(-not (App-Fermer 'OUTLOOK')){ return Rep $false 'Fermez Outlook, puis recommencez.' }; [void](Modules-Couper 'Outlook' $false); $x=Rep $true 'Les modules sont coupés. Rouvrez Outlook pour essayer.'; $x.vu=$true; if(-not @(Modules 'Outlook').Count){ $x.fini=$true }; $x };a={ [void](Modules-Couper 'Outlook' $true); $x=Rep $true 'Les modules sont coupés. Rouvrez Outlook pour essayer.'; $x.vu=$true; $x }}
$global:REP.m_ost=@{u={ Outl-Scan }}
$global:REP.t_mod=@{u={ Tb-Moderne 'microsoft' }}
$global:REP.w_fant=@{u={ $n=0; foreach($a in 'WINWORD','EXCEL','POWERPNT'){ foreach($x in @(Get-Process $a -EA SilentlyContinue|Where-Object{ $_.MainWindowHandle -eq 0 -or -not $_.Responding })){ $x|Stop-Process -Force -EA SilentlyContinue; $n++ } }; Rep $true 'C''est fermé. Rouvrez votre document : Office vous proposera la dernière version gardée.' }}
$global:ACT.mailfond=@{u={ param($o) $a=[string]$o.app; if(-not $a){ $a=[string](& $global:LIREMAIL $null).mailapp }; Courrier-Fond $a }}
$global:ACT.outlscan=@{u={ Outl-Scan }}
$global:ACT.tboauth=@{u={ if(-not (Tb-Profil)){ return Rep $false 'Thunderbird n''est pas installé sur cet ordinateur.' }; Tb-Moderne 'gmail|microsoft|yahoo' }}
$global:ACT.pj=@{u={ $n=Outl-Pieces; Rep $true "J'ai vidé $n pièce$(if($n -gt 1){'s'}) jointe$(if($n -gt 1){'s'}) temporaire$(if($n -gt 1){'s'}). Rouvrez votre mail et essayez." }}
$global:ACT.officefond=@{u={ foreach($n in 'WINWORD','EXCEL','POWERPNT','OUTLOOK'){ if(-not (App-Fermer $n)){ return Rep $false 'Enregistrez vos documents, fermez Word, Excel et Outlook, puis recommencez.' } }
    foreach($a in 'Word','Excel','PowerPoint'){ [void](Modules-Couper $a $false); foreach($k in 'StartupItems','DisabledItems'){ Remove-Item "$($global:OFF)\$a\Resiliency\$k" -Recurse -Force -EA SilentlyContinue } }
    $m="$env:APPDATA\Microsoft\Templates\Normal.dotm"; if(Test-Path $m){ Move-Item $m ($m -replace 'dotm$','agent') -Force -EA SilentlyContinue }; foreach($x in @(Get-ChildItem "$env:APPDATA\Microsoft\Excel" -Filter 'Excel15.xlb' -EA SilentlyContinue)){ Rename-Item $x.FullName 'Excel15.agent' -Force -EA SilentlyContinue }; Rep $true };a={ foreach($a in 'Word','Excel','PowerPoint'){ [void](Modules-Couper $a $true) }; $r=Office-Reparer 'QuickRepair'; if($r.ok){ $r.dit='Word et Excel sont remis à neuf et réparés. Ouvrez Word pour essayer.' }; $r }}
