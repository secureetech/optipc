# Essai sur un vrai Windows : tous les contrôles, puis des réparations sur des pannes fabriquées.
param([string]$partie='')
$ErrorActionPreference='Stop'; $exe=(Resolve-Path seul/AgentVirtuel.exe).Path; $rates=@()
function Agent([string[]]$d){ $f="$PWD\resultat\$([guid]::NewGuid().ToString('N')).txt"; $a=(@('-essai',$f)+$d|ForEach-Object{ '"'+($_ -replace '"','\"')+'"' }) -join ' '; $p=Start-Process $exe $a -PassThru; if(-not $p.WaitForExit(420000)){ $p.Kill(); if(Test-Path $f){ Get-Content $f -Encoding UTF8|ForEach-Object{ Write-Host $_ } }; Verif "terminé à temps : $d" $false; return }; $l=@(Get-Content $f -Encoding UTF8); $l|ForEach-Object{ Write-Host $_ }; Remove-Item $f; $l }
function Verif([string]$n,$ok){ if($ok){ Write-Host "  BON : $n" }else{ Write-Host "  RATE : $n"; $script:rates+=$n } }
$env:AGENT_ESSAI='1'   # licence supposée active, sur ce serveur d'essai seulement
if($partie -eq 'lire'){
Write-Host '== contrôles'
$l=Agent @('lire|base','lire|imp','lire|net','lire|son','lire|maj','lire|nav','lire|word','lire|mail','lire|app','lire|disk','lire|pil','lire|mat','liste|x','licence|x')
foreach($s in 'base','imp','net','son','maj','nav','word','mail','app','disk','pil','mat'){ $x=@($l|Where-Object{ $_ -like "lire $s *" })[0]; Verif "lecture $s" ($x -and $x -notmatch '"ok":false') }
}
if($partie -eq 'imprimante'){
Write-Host '== imprimante fabriquée'
Add-PrinterDriver -Name 'Generic / Text Only' -EA SilentlyContinue
if(-not (Get-PrinterDriver -Name 'Generic / Text Only' -EA SilentlyContinue)){ Add-PrinterDriver -Name 'Microsoft Print To PDF' -EA SilentlyContinue }
$drv=@('Generic / Text Only','Microsoft IPP Class Driver','Microsoft enhanced Point and Print compatibility driver'|Where-Object{ Get-PrinterDriver -Name $_ -EA SilentlyContinue })[0]
Write-Host "pilote : $drv"; Get-PrinterDriver|ForEach-Object{ Write-Host "  $($_.Name)" }
if($drv){
  Add-PrinterPort -Name 'IP_192.0.2.10' -PrinterHostAddress '192.0.2.10'
  Add-Printer -Name 'HP DeskJet 2710 series' -DriverName $drv -PortName 'IP_192.0.2.10'
  # pause + document bloqué
  $w=Get-CimInstance Win32_Printer -Filter "Name='HP DeskJet 2710 series'"; [void](Invoke-CimMethod -InputObject $w -MethodName Pause)
  'essai'|Out-Printer -Name 'HP DeskJet 2710 series'; Start-Sleep 5
  Write-Host "travaux : $(@(Get-PrintJob -PrinterName 'HP DeskJet 2710 series').Count)"
  $l=Agent @('lire|imp'); Verif 'imprimante vue' ("$l" -match 'DeskJet 2710'); Verif 'injoignable vue' ("$l" -match '"vue":0'); Verif 'pas par défaut vu' ("$l" -match 'i_def')
  $l=Agent @('rep|i_def','rep|i_pause|{"imp":"HP DeskJet 2710 series"}'); Verif 'défaut remis' ((Get-CimInstance Win32_Printer -Filter "Default=TRUE").Name -eq 'HP DeskJet 2710 series')
  $l=Agent @('ADMIN','rep|i_pause|{"imp":"HP DeskJet 2710 series"}','rep|i_file'); Verif 'pause enlevée' (-not ((Get-CimInstance Win32_Printer -Filter "Name='HP DeskJet 2710 series'").PrinterState -band 1)); Verif 'file vidée' (@(Get-PrintJob -PrinterName 'HP DeskJet 2710 series').Count -eq 0); Verif 'service relancé' ((Get-Service Spooler).Status -eq 'Running')
  Stop-Service Spooler -Force; $l=Agent @('lire|imp'); Verif 'service arrêté vu' ("$l" -match 'i_serv'); $l=Agent @('ADMIN','rep|i_serv'); Verif 'service réparé' ((Get-Service Spooler).Status -eq 'Running')
  $l=Agent @('ADMIN','act|reimp|{"imp":"HP DeskJet 2710 series"}'); Verif 'réinstallée' ([bool](Get-Printer -Name 'HP DeskJet 2710 series' -EA SilentlyContinue))
}
}
if($partie -eq 'reglages'){
Write-Host '== réglages'
$k='HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
$l=Agent @('reg|Passer en sombre ou en clair::Mettre en sombre'); Verif 'sombre' ((Get-ItemProperty $k).AppsUseLightTheme -eq 0)
$l=Agent @('avant|x'); Verif 'remis comme avant' ((Get-ItemProperty $k).AppsUseLightTheme -ne 0 -and "$l" -match '"ok":true')
$l=Agent @('reg|Voir la version de Windows et le nom de l''ordinateur::Me l''écrire ici','reg|Régler la barre du bas::Menu à gauche'); Verif 'barre à gauche' ((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced').TaskbarAl -eq 0)
Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' ProxyEnable 1; Set-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' ProxyServer '127.0.0.1:9'
$l=Agent @('lire|net'); Verif 'proxy vu' ("$l" -match 'n_proxy'); $l=Agent @('rep|n_proxy'); Verif 'proxy enlevé' ((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings').ProxyEnable -eq 0)
}
if($partie -eq 'outils'){
Write-Host '== outils avec droits administrateur'
$l=Agent @('ADMIN','act|heure','act|optim','act|arret','act|store','act|msi','act|usbv','act|index','rep|n_dns','rep|n_web','act|sonrep','rep|place','act|point','act|partage','act|def')
foreach($x in 'heure','optim','arret','msi','usbv','index'){ $y=@($l|Where-Object{ $_ -like "act $x *" })[0]; Verif "action $x" ($y -match '"ok":true') }
Verif 'Internet réparé' ("$(@($l|Where-Object{ $_ -like 'rep n_web *' }))" -match '"ok":true')
}
if($partie -eq 'tb'){
Write-Host '== Thunderbird fabriqué'
$b="$env:APPDATA\Thunderbird"; New-Item -ItemType Directory -Force "$b\Profiles\a.default-release\Mail\Local Folders"|Out-Null
[IO.File]::WriteAllText("$b\profiles.ini","[InstallD78]`r`nDefault=Profiles/a.default-release`r`n`r`n[Profile0]`r`nName=default`r`nIsRelative=1`r`nPath=Profiles/a.default-release`r`nDefault=1`r`n")
[IO.File]::WriteAllText("$b\Profiles\a.default-release\prefs.js",(@('user_pref("mail.identity.id1.useremail", "jean@gmail.com");','user_pref("mail.server.server1.hostname", "imap.faux.invalid");','user_pref("mail.server.server1.type", "imap");','user_pref("mail.server.server1.userName", "jean@gmail.com");','user_pref("mail.server.server1.socketType", 3);','user_pref("network.online", false);') -join "`r`n"))
$l=Agent @('lire|mail'); Verif 'Thunderbird vu' ("$l" -match '"mailapp":"tb"'); Verif 'hors ligne vu' ("$l" -match 't_ligne'); Verif 'serveur faux vu' ("$l" -match 't_ent')
$l=Agent @('rep|t_ent','rep|t_ligne','lire|mail'); $t=Get-Content "$b\Profiles\a.default-release\prefs.js" -Raw; Verif 'serveur corrigé' ($t -match 'imap\.gmail\.com'); Verif 'remis en ligne' ($t -match '"network\.online", true')
}
if($partie -eq 'fin'){
Write-Host '== sans licence'
$env:AGENT_ESSAI=''; Remove-Item "$env:LOCALAPPDATA\AgentVirtuel\offerte.txt" -EA SilentlyContinue
$l=Agent @('rep|n_proxy','act|file','licence|x'); Verif 'réparation bloquée sans licence' ("$l" -match '"premium":true'); Verif 'réparation offerte proposée' ("$l" -match '"offre":true')
Write-Host '== réparation offerte'
$l=Agent @('licence|offerte','rep|n_proxy'); Verif 'offerte accordée' ("$(@($l|Where-Object{ $_ -like 'rep n_proxy *' }))" -match '"ok":true')
$l=Agent @('licence|finie','rep|n_proxy','licence|offerte','licence|x'); Verif 'bloquée après la réparation offerte' ("$(@($l|Where-Object{ $_ -like 'rep n_proxy *' }))" -match '"premium":true'); Verif 'pas de deuxième offerte' ("$(@($l|Where-Object{ $_ -like 'licence offerte *' }))" -match '"ok":false' -and "$l" -match '"offre":false')
Remove-Item "$env:LOCALAPPDATA\AgentVirtuel\offerte.txt"; $l=Agent @('licence|offerte'); Verif 'le serveur se souvient' ("$l" -match '"ok":false')
}
if($partie -eq 'lent'){
Write-Host '== accélérer, puis remettre comme avant'
$ru='HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; $rm='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'; $au='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; $am='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run'; $af='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder'
foreach($k in $ru,$rm,$au){ if(-not(Test-Path $k)){ New-Item $k -Force|Out-Null } }
Set-ItemProperty $ru 'Truc Inconnu' '"C:\Program Files\TrucInconnu\truc.exe" /bg'; Set-ItemProperty $ru 'OneDrive' '"C:\Users\x\AppData\Local\Microsoft\OneDrive\OneDrive.exe" /background'; Set-ItemProperty $ru 'com.squirrel.Teams.Teams' '"C:\Users\x\AppData\Local\Microsoft\Teams\Update.exe"'; Set-ItemProperty $ru 'DejaCoupe' '"C:\Jeu\jeu.exe"'
New-ItemProperty $au 'DejaCoupe' -Value ([byte[]](3,0,0,0,9,9,9,9,9,9,9,9)) -PropertyType Binary -Force|Out-Null; New-ItemProperty $au 'Truc Inconnu' -Value ([byte[]](2,0,0,0,0,0,0,0,0,0,0,0)) -PropertyType Binary -Force|Out-Null
Set-ItemProperty $rm 'AvastUI.exe' '"C:\Program Files\Avast Software\Avast\AvLaunch.exe"'; Set-ItemProperty $rm 'HP Software Update' '"C:\Program Files (x86)\HP\HP Software Update\HPWuSchd2.exe"'; Set-ItemProperty $rm 'RtkAudUService' '"C:\Windows\System32\DriverStore\FileRepository\r\RtkAudUService64.exe" -background'; Set-ItemProperty $rm 'Machin Player' '"C:\Program Files\Machin\player.exe"'
$sh=(New-Object -ComObject WScript.Shell).CreateShortcut("$([Environment]::GetFolderPath('Startup'))\Bidule Chat.lnk"); $sh.TargetPath='C:\Windows\notepad.exe'; $sh.Save(); $sh=(New-Object -ComObject WScript.Shell).CreateShortcut("$([Environment]::GetFolderPath('Startup'))\Chat Exotique.lnk"); $sh.TargetPath='C:\Program Files\7-Zip\7zFM.exe'; $sh.Save()
$noms='DiagTrack','dmwappushservice','XblAuthManager','XblGameSave','XboxNetApiSvc','Fax','MapsBroker','RetailDemo','RemoteRegistry','WSearch','SysMain','Spooler','wuauserv'
Set-Service DiagTrack -StartupType Automatic -EA SilentlyContinue; Start-Service DiagTrack -EA SilentlyContinue
function Etat { $o=@(); foreach($k in $au,$am,$af){ $o+="[$k]"; if(Test-Path $k){ $i=Get-Item $k; foreach($n in ($i.GetValueNames()|Sort-Object)){ $o+="$n=$($i.GetValue($n) -join ',')" } } }; foreach($n in $noms){ $s=Get-CimInstance Win32_Service -Filter "Name='$n'" -EA SilentlyContinue; if($s){ $o+="$n=$($s.StartMode) $((Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Services\$n" -Name DelayedAutostart -EA SilentlyContinue).DelayedAutostart)" } }; $o+="transparence=$((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize').EnableTransparency)"; $o+="barre=$((Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced').TaskbarAnimations)"; $o+="lissage=$((Get-ItemProperty 'HKCU:\Control Panel\Desktop').FontSmoothing)"; $o+="masque=$((Get-ItemProperty 'HKCU:\Control Panel\Desktop').UserPreferencesMask -join ',')"; $o+="reduire=$((Get-ItemProperty 'HKCU:\Control Panel\Desktop\WindowMetrics').MinAnimate)"; $o }
$e0=Etat; $l=Agent @('act|vite','act|effets'); $l2=Agent @('ADMIN','act|disque','act|vite','act|serv'); $e1=Etat
function Coupe($k,$n){ $v=(Get-ItemProperty $k -Name $n -EA SilentlyContinue).$n; [bool]($v -and ($v[0] -band 1)) }
Verif 'logiciel inconnu coupé' (Coupe $au 'Truc Inconnu'); Verif 'déjà coupé, pas recompté' ("$l" -notmatch 'DejaCoupe'); Verif 'Teams coupé' (Coupe $au 'com.squirrel.Teams.Teams'); Verif 'OneDrive gardé' (-not (Coupe $au 'OneDrive')); Verif 'Machin coupé (accord Windows)' (Coupe $am 'Machin Player'); Verif 'raccourci coupé' (Coupe $af 'Chat Exotique.lnk')
foreach($n in 'AvastUI.exe','HP Software Update','RtkAudUService','SecurityHealth'){ Verif "$n gardé" (-not (Coupe $am $n)) }
Verif 'DiagTrack coupé' ((Get-CimInstance Win32_Service -Filter "Name='DiagTrack'").StartMode -eq 'Disabled'); foreach($n in 'WSearch','SysMain','Spooler','wuauserv'){ Verif "$n pas touché" (@($e0|Where-Object{ $_ -like "$n=*" }) -join '' -eq (@($e1|Where-Object{ $_ -like "$n=*" }) -join '')) }
Verif 'transparence coupée' ("$e1" -match 'transparence=0'); Verif 'lissage des lettres gardé' ((@($e0) -like 'lissage=*')[0] -eq (@($e1) -like 'lissage=*')[0]); Verif 'disque lu' ("$l2" -match '"niv":"ok"')
$l=Agent @('act|vite','act|effets'); $l=Agent @('act|remets'); $l=Agent @('ADMIN','act|remets'); $e2=Etat
$dif=Compare-Object $e0 $e2; foreach($x in $dif){ Write-Host "  différence $($x.SideIndicator) $($x.InputObject)" }; Verif 'tout est remis exactement comme avant' (-not @($dif|Where-Object{ $_.InputObject -notmatch '^(transparence|barre)=$|^\[' }).Count)
Write-Host '== avis sur de faux disques'
$src=(Get-Content app/agent/moteur/accelerer.ps1 -Raw -Encoding UTF8); $global:ACT=@{}; . ([scriptblock]::Create($src))
foreach($t in @(@{sante='Healthy';abimes=0},'ok'),@(@{sante='Unhealthy';abimes=0},'changer'),@(@{sante='Healthy';annonce=$true;abimes=0},'changer'),@(@{sante='Healthy';usure=97;abimes=0},'changer'),@(@{sante='Healthy';usure=82;abimes=0},'voir'),@(@{sante='Healthy';usure=40;abimes=0},'ok'),@(@{sante='Warning';abimes=0},'voir'),@(@{sante='Healthy';abimes=3},'voir'),@(@{sante='Healthy';abimes=40},'changer'),@(@{sante='Healthy';perdus=2;abimes=0},'voir'),@(@{sante='Healthy';perdus=2;abimes=5},'changer')){ $a=Disque-Avis $t[0]; Verif "avis $($t[1]) : $($a.pourquoi)" ($a.niv -eq $t[1]) }
}
if($partie -eq 'client'){
Write-Host '== tout, avec le compte du client'
$f=Get-Content app/agent/ui/fait.json -Raw -Encoding UTF8|ConvertFrom-Json
$l=Agent @($f.reg|ForEach-Object{ "reg|$_" })
$l+=Agent @($f.ord|Where-Object{ $_ -notmatch 'teind|edémar|eille|errouill' }|ForEach-Object{ "ord|$_" })
$l+=Agent @($f.rep|Where-Object{ $_ -notin 'jours' }|ForEach-Object{ "rep|$_" })
$l+=Agent @($f.act|Where-Object{ $_ -notin 'redem' }|ForEach-Object{ "act|$_" })
$k=@($l|Where-Object{ $_ -match '"detail"' }); Write-Host "ERREURS INTERNES : $($k.Count) sur $(@($l).Count)"; $k|ForEach-Object{ Write-Host "  ERREUR $_" }
}
if($partie -eq 'tout'){
Write-Host '== tous les réglages, ordres et réparations'
$f=Get-Content app/agent/ui/fait.json -Raw -Encoding UTF8|ConvertFrom-Json
$l=Agent (@('ADMIN')+@($f.reg|ForEach-Object{ "reg|$_" })+@($f.ord|Where-Object{ $_ -notmatch 'teind|edémar|eille|errouill' }|ForEach-Object{ "ord|$_" }))
$l+=Agent (@('ADMIN')+@($f.rep|Where-Object{ $_ -notin 'jours','n_wifi','n_carte','w_fich','w_compl','j_fic','sante' }|ForEach-Object{ "rep|$_" }))
$l+=Agent (@('ADMIN')+@($f.act|Where-Object{ $_ -notin 'redem','sys','maj','office','officeplus','propre','entretien','chk','net','compo','arret','analyse','pil' }|ForEach-Object{ "act|$_" }))
$k=@($l|Where-Object{ $_ -match '"detail"' }); Write-Host "ERREURS INTERNES : $($k.Count) sur $(@($l).Count)"; $k|ForEach-Object{ Write-Host "  ERREUR $_" }
}
$j="$env:LOCALAPPDATA\AgentVirtuel\journal.txt"; if(Test-Path $j){ Write-Host '== journal'; Get-Content $j -Encoding UTF8|Select-Object -First 120|ForEach-Object{ Write-Host $_ } ; Copy-Item $j resultat\ }
if($rates.Count){ throw "$($rates.Count) raté(s) : $($rates -join ', ')" }; Write-Host 'TOUT EST BON'
