# Essai sur un vrai Windows : tous les contrôles, puis des réparations sur des pannes fabriquées.
param([string]$partie='')
$ErrorActionPreference='Stop'; $exe=(Resolve-Path seul/AgentVirtuel.exe).Path; $rates=@()
function Agent([string[]]$d){ $f="$PWD\resultat\$([guid]::NewGuid().ToString('N')).txt"; $a=(@('-essai',$f)+$d|ForEach-Object{ '"'+($_ -replace '"','\"')+'"' }) -join ' '; $p=Start-Process $exe $a -PassThru; if(-not $p.WaitForExit($(if($script:attente){$script:attente}else{420000}))){ $p.Kill(); if(Test-Path $f){ Get-Content $f -Encoding UTF8|ForEach-Object{ Write-Host $_ } }; Verif "terminé à temps : $d" $false; return }; $l=@(Get-Content $f -Encoding UTF8); $l|ForEach-Object{ Write-Host $_ }; Remove-Item $f; $l }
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
if($partie -eq 'impfond'){
Write-Host '== fausse imprimante allumée sur le réseau (ports 9100, 631 et SNMP)'
$ip=@([Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()|Where-Object{ [string]$_.OperationalStatus -eq 'Up' }|ForEach-Object{ $p=$_.GetIPProperties(); if(@($p.GatewayAddresses|Where-Object{ [string]$_.Address.AddressFamily -eq 'InterNetwork' }).Count){ $p.UnicastAddresses|Where-Object{ [string]$_.Address.AddressFamily -eq 'InterNetwork' }|ForEach-Object{ [string]$_.Address } } })[0]; Write-Host "adresse : $ip"
$fi="$PWD\resultat\papier.txt"; function Papier($v){ [IO.File]::WriteAllText($fi,$v) }; Papier 'ok'
$py=Start-Process python "app/agent/essais/imprimante.py `"$fi`" `"$PWD\resultat\recu.bin`"" -PassThru -RedirectStandardOutput resultat\py.txt -RedirectStandardError resultat\pyerr.txt; Start-Sleep 4; Get-Content resultat\pyerr.txt -EA SilentlyContinue|Select-Object -First 5|ForEach-Object{ Write-Host $_ }
Stop-Service Spooler -Force; Get-ChildItem "$env:windir\System32\spool\PRINTERS"|Remove-Item -Force; Start-Service Spooler; Start-Sleep 3; foreach($p in @(Get-Printer|Where-Object{ $_.Name -like 'HP DeskJet*' })){ Remove-Printer -Name $p.Name }; Start-Sleep 3
$drv=@('Generic / Text Only','Microsoft Print To PDF'|Where-Object{ Add-PrinterDriver -Name $_ -EA SilentlyContinue; Get-PrinterDriver -Name $_ -EA SilentlyContinue })[0]; Write-Host "pilote : $drv"
Add-PrinterPort -Name "IP_$ip" -PrinterHostAddress $ip -EA SilentlyContinue; Add-Printer -Name 'HP DeskJet 2710 series' -DriverName 'Generic / Text Only' -PortName "IP_$ip"
$l=Agent @('lire|imp'); Verif 'encre lue' ("$l" -match 'noir 40 %'); Verif 'aucun blocage' ("$l" -notmatch '"ko":\[[^\]]*i_etat')
Papier 'vide'; $l=Agent @('lire|imp'); Verif 'plus de papier, vu' ("$l" -match 'plus de papier'); $l=Agent @('ADMIN','act|impfond|{"imp":"HP DeskJet 2710 series"}'); Verif 'réparation : dit le papier' ("$l" -match '"guide":"imprimante pas de papier"')
Papier 'bourrage'; $l=Agent @('lire|imp'); Verif 'bourrage vu' ("$l" -match 'papier est coinc'); Papier 'ok'
Remove-Item resultat\recu.bin -EA SilentlyContinue; Invoke-CimMethod -InputObject (Get-CimInstance Win32_Printer -Filter "Name='HP DeskJet 2710 series'") -MethodName Pause|Out-Null; 'bloque'|Out-Printer -Name 'HP DeskJet 2710 series'
$l=Agent @('ADMIN','act|impfond|{"imp":"HP DeskJet 2710 series"}'); Verif 'réparation complète' (@($l|Where-Object{ $_ -like 'act impfond *' }) -match '"ok":true'); Start-Sleep 3; Verif 'la page de test est arrivée à l''imprimante' ((Test-Path resultat\recu.bin) -and (Get-Item resultat\recu.bin).Length -gt 100)
$l=Agent @('act|piece|{"g":"imp","imp":"HP DeskJet 2710 series"}','act|piece|{"g":"son"}','act|piece|{"g":"net"}','act|piece|{"g":"usb"}','act|piece|{"g":"ecran"}','act|piece|{"g":"clav"}'); $l|Where-Object{ $_ -like 'act piece*' }|ForEach-Object{ Write-Host "  $_" }; Verif 'pièce : imprimante vue sur la box' ("$l" -match '"lien":"reseau"' -and "$l" -match 'répond sur la box'); Verif 'pièce : chaque sujet répond' (@($l|Where-Object{ $_ -like 'act piece*' -and $_ -match '"ok":true' }).Count -eq 6)
Add-PrinterPort -Name 'USB001' -EA SilentlyContinue; if(Get-PrinterPort -Name 'USB001' -EA SilentlyContinue){ Add-Printer -Name 'Canon MG3650 essai' -DriverName 'Generic / Text Only' -PortName 'USB001'; $l=Agent @('ADMIN','lire|imp|{"imp":"Canon MG3650 essai"}','act|piece|{"g":"imp","imp":"Canon MG3650 essai"}','act|impfond|{"imp":"Canon MG3650 essai"}'); $l|ForEach-Object{ Write-Host "  $_" }; Verif 'câble débranché : le dit et propose le test' (@($l|Where-Object{ $_ -like 'act impfond *' }) -match '"piece":"imp"'); Remove-Printer -Name 'Canon MG3650 essai' }
Write-Host '== mauvaise adresse : retrouvée toute seule ?'
Add-PrinterPort -Name 'IP_192.0.2.77' -PrinterHostAddress '192.0.2.77' -EA SilentlyContinue; Set-Printer -Name 'HP DeskJet 2710 series' -PortName 'IP_192.0.2.77'
$l=Agent @('lire|imp'); Write-Host "réseau exclu car la fausse imprimante est l'ordinateur lui-même : $l".Substring(0,90)
$env:AGENT_IMP=$ip; $l=Agent @('lire|imp'); Verif 'mauvaise adresse vue' ("$l" -match '"ko":\[[^\]]*i_port'); $l=Agent @('ADMIN','rep|i_port|{"imp":"HP DeskJet 2710 series"}'); Verif 'adresse corrigée' ((Get-Printer -Name 'HP DeskJet 2710 series').PortName -eq "IP_$ip" -and "$l" -match '"ok":true')
Write-Host '== aucune imprimante installée : installée toute seule ?'
foreach($p in @(Get-Printer|Where-Object{ $_.Name -like 'HP DeskJet*' })){ Remove-Printer -Name $p.Name }; $l=Agent @('ADMIN','act|impajout'); $n=@(Get-Printer|Where-Object{ $_.Name -like 'HP DeskJet*' }); foreach($p in $n){ Write-Host "  installée : $($p.Name), $($p.DriverName), $($p.PortName)" }; Verif 'imprimante installée toute seule' ($n.Count -eq 1)
$env:AGENT_IMP=''; Write-Host '== service cassé'; Stop-Service Spooler -Force; Remove-Item "$env:windir\System32\spool\PRINTERS" -Recurse -Force -EA SilentlyContinue; Set-Service Spooler -StartupType Disabled
$l=Agent @('ADMIN','rep|i_serv','rep|i_crash'); Verif 'service réparé' ((Get-Service Spooler).Status -eq 'Running' -and (Test-Path "$env:windir\System32\spool\PRINTERS")); Verif 'pilotes isolés' ((Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers').PrintDriverIsolationOverrideCompat -eq 1)
$py|Stop-Process -Force -EA SilentlyContinue; Get-Content resultat\pyerr.txt -EA SilentlyContinue|Select-Object -Last 5|ForEach-Object{ Write-Host "py : $_" }
}
if($partie -eq 'courrier'){
Write-Host '== Outlook fabriqué'
$b='HKCU:\Software\Microsoft\Office\16.0\Outlook'; $k="$b\Profiles\Outlook\9375CFF0413111d3B88A00104B2A6676\00000002"; New-Item $k -Force|Out-Null; Set-ItemProperty $b DefaultProfile 'Outlook'
function Bin($n,$v){ New-ItemProperty $k -Name $n -PropertyType Binary -Value ([Text.Encoding]::Unicode.GetBytes($v+[char]0)) -Force|Out-Null }; Bin 'Email' 'jean@orange.fr'; Bin 'IMAP Server' 'imap.faux.invalid'; Bin 'SMTP Server' 'smtp.faux.invalid'; Set-ItemProperty $k 'IMAP Port' 143 -Type DWord; Set-ItemProperty $k 'SMTP Port' 25 -Type DWord
New-Item 'HKCU:\Software\Microsoft\Office\Outlook\Addins\Truc.Module' -Force|Out-Null; Set-ItemProperty 'HKCU:\Software\Microsoft\Office\Outlook\Addins\Truc.Module' LoadBehavior 3 -Type DWord; Set-ItemProperty 'HKCU:\Software\Microsoft\Office\Outlook\Addins\Truc.Module' FriendlyName 'Truc'
Remove-Item "$env:APPDATA\Thunderbird" -Recurse -Force -EA SilentlyContinue
$l=Agent @('lire|mail'); Verif 'Outlook vu' ("$l" -match '"mailapp":"oc"'); Verif 'serveurs faux vus' ("$l" -match 'm_ent' -and "$l" -match 'm_sor' -and "$l" -match 'imap.faux.invalid')
$l=Agent @('rep|m_ent','rep|m_sor','rep|m_compl'); $g=Get-Item $k; $h=[Text.Encoding]::Unicode.GetString($g.GetValue('IMAP Server')).TrimEnd([char]0); $s=[Text.Encoding]::Unicode.GetString($g.GetValue('SMTP Server')).TrimEnd([char]0); Write-Host "  entrant $h $($g.GetValue('IMAP Port')), sortant $s $($g.GetValue('SMTP Port'))"
Verif 'serveur entrant officiel' ($h -eq 'imap.orange.fr' -and $g.GetValue('IMAP Port') -eq 993); Verif 'serveur sortant officiel' ($s -eq 'smtp.orange.fr' -and $g.GetValue('SMTP Port') -eq 465); Verif 'copie du profil' (Test-Path "$env:LOCALAPPDATA\AgentVirtuel\outlook-profil.reg"); Verif 'module coupé' ((Get-ItemProperty 'HKCU:\Software\Microsoft\Office\Outlook\Addins\Truc.Module').LoadBehavior -eq 2)
Write-Host '== Thunderbird : connexion Microsoft et remise à neuf'
Remove-Item $b -Recurse -Force; $t="$env:APPDATA\Thunderbird"; $d="$t\Profiles\a.default-release"; New-Item -ItemType Directory -Force "$d\ImapMail\x","$d\Mail\Local Folders"|Out-Null; [IO.File]::WriteAllText("$t\profiles.ini","[InstallD78]`r`nDefault=Profiles/a.default-release`r`n")
[IO.File]::WriteAllText("$d\prefs.js",(@('user_pref("mail.identity.id1.useremail", "jean@hotmail.fr");','user_pref("mail.server.server1.hostname", "outlook.office365.com");','user_pref("mail.server.server1.port", 993);','user_pref("mail.server.server1.socketType", 3);','user_pref("mail.server.server1.type", "imap");','user_pref("mail.server.server1.userName", "jean@hotmail.fr");','user_pref("mail.server.server1.authMethod", 3);','user_pref("mail.smtpserver.smtp1.hostname", "smtp-mail.outlook.com");','user_pref("mail.smtpserver.smtp1.port", 587);','user_pref("mail.smtpserver.smtp1.try_ssl", 2);','user_pref("mail.smtpserver.smtp1.username", "jean@hotmail.fr");') -join "`n")); 'x'|Set-Content "$d\ImapMail\x\INBOX.msf"; 'mails'|Set-Content "$d\ImapMail\x\INBOX"; 'x'|Set-Content "$d\global-messages-db.sqlite"
$l=Agent @('lire|mail'); Verif 'ancienne connexion vue' ("$l" -match '"ko":\[[^\]]*t_mod'); $l=Agent @('act|mailfond|{"app":"tb"}'); $p=Get-Content "$d\prefs.js" -Raw; Verif 'connexion moderne' (([regex]::Matches($p,'authMethod", 10\)')).Count -eq 2); Verif 'index à neuf, mails gardés' (-not (Test-Path "$d\ImapMail\x\INBOX.msf") -and (Test-Path "$d\ImapMail\x\INBOX") -and -not (Test-Path "$d\global-messages-db.sqlite"))
Write-Host '== Word fantôme et erreurs prévues'
$l=Agent @('act|tboauth','act|pj','act|outlscan','rep|w_fant','rep|m_fant','rep|m_ost','act|officefond'); $l+=Agent @('ADMIN','act|officefond','rep|m_compl'); Verif 'aucune erreur interne' (-not @($l|Where-Object{ $_ -match '"detail":"[^"]' }).Count); $l|Where-Object{ $_ -match '"detail":"[^"]' }|ForEach-Object{ Write-Host "  $_" }
}
if($partie -eq 'fichiers'){
Write-Host '== fichiers'
$d="$PWD\resultat\Mes fichiers été"; New-Item -ItemType Directory -Force $d|Out-Null; python app/agent/essais/fichiers.py "$d"; & tar.exe --version|ForEach-Object{ Write-Host $_ }
function Fich($n){ $q='act|fichier|{"f":"'+("$d\$n" -replace '\\','\\')+'"}'; $z=Agent @($q); "$z" }
foreach($t in @('bon.pdf','bon'),@('coupe.pdf','incomplet'),@('sale.pdf','abime'),@('page.pdf','page'),@('faux.pdf','danger'),@('photo.pdf','nom'),@('vide.pdf','vide'),@('protege.pdf','protege'),@('bon.zip','bon'),@('abime.zip','abime'),@('coupe.zip','abime'),@('mdp.zip','motdepasse'),@('doc.docx','bon'),@('coupe.docx','abime')){ Verif "$($t[0]) : $($t[1])" ((Fich $t[0]) -match "`"etat`":`"$($t[1])`"") }
function Rep-Fich($n){ $q='act|fichierok|{"f":"'+("$d\$n" -replace '\\','\\')+'"}'; $z=Agent @($q); "$z" }
$x=Rep-Fich 'bon.zip'; Verif 'zip sorti' (@(Get-ChildItem "$d\bon" -File -EA SilentlyContinue).Count -eq 5); $x=Rep-Fich 'coupe.zip'; Verif 'zip coupé : une partie sauvée' (@(Get-ChildItem "$d\coupe" -File -EA SilentlyContinue).Count -ge 1)
$x=Rep-Fich 'sale.pdf'; Verif 'pdf nettoyé' ((Test-Path "$d\sale (réparé).pdf") -and (Get-Content "$d\sale (réparé).pdf" -TotalCount 1) -like '%PDF*'); $x=Rep-Fich 'photo.pdf'; Verif 'bon nom' (Test-Path "$d\photo.jpg")
if(Test-Path "$d\bon.7z"){ $x=Rep-Fich 'bon.7z'; Verif '7z sorti' (@(Get-ChildItem "$d\bon (2)" -File -EA SilentlyContinue).Count -ge 1) }
$x=Rep-Fich 'mdp.zip'; Verif 'zip avec mot de passe : 7-Zip' ($x -match '7-Zip est ouvert'); Get-Process 7zFM,msedge,explorer -EA SilentlyContinue|Where-Object{ $_.ProcessName -ne 'explorer' }|Stop-Process -Force -EA SilentlyContinue
}
if($partie -eq 'plus'){
Write-Host '== suite des réparations'
$l=Agent @('act|battetat','act|gros','act|proglist'); Verif 'liste des logiciels' ("$l" -match '"id":"HKLM'); Verif 'batterie absente dite' ("$l" -match 'ne voit pas de batterie')
$d="$PWD\resultat\Forcer"; New-Item -ItemType Directory $d -Force|Out-Null; $n=@{}; foreach($x in 'libre','tenu','noyau'){ 'a'|Set-Content "$d\$x.txt" }
$t=Start-Process powershell "-NoProfile -Command `"`$s=[IO.File]::Open('$d\tenu.txt','Open','Read','None'); Start-Sleep 300`"" -PassThru -WindowStyle Hidden; Start-Sleep 4
foreach($x in 'libre','tenu'){ $q='act|force|{"f":"'+("$d\$x.txt" -replace '\\','\\')+'"}'; $l=Agent @('ADMIN',$q); Verif "fichier $x supprimé" (-not (Test-Path "$d\$x.txt")) }; $l=Agent @('ADMIN','act|force|{"f":"C:\\Windows\\win.ini"}'); Verif 'fichier de Windows protégé' (Test-Path C:\Windows\win.ini)
$s="$d\noyau.txt"; $h=[IO.File]::Open($s,'Open','Read','None'); $q='act|force|{"f":"'+($s -replace '\\','\\')+'"}'; Write-Host '== désinstaller'
$h.Close(); $b='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'; New-Item "$b\Mort" -Force|Out-Null; Set-ItemProperty "$b\Mort" DisplayName 'Logiciel mort'; Set-ItemProperty "$b\Mort" UninstallString '"C:\Rien\unins.exe"'
[IO.File]::WriteAllText("$d\u.cmd","reg delete HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\Vivant /f"); New-Item "$b\Vivant" -Force|Out-Null; Set-ItemProperty "$b\Vivant" DisplayName 'Logiciel vivant'; Set-ItemProperty "$b\Vivant" UninstallString "`"$env:windir\System32\cmd.exe`" /c `"$d\u.cmd`""
foreach($x in 'Mort','Vivant'){ $q='act|desin|{"id":"HKLM:\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\'+$x+'"}'; $l=Agent @('ADMIN',$q); Verif "$x désinstallé" (-not (Test-Path "$b\$x")) }
$l=Agent @('ADMIN','act|desin|{"id":"HKLM:\\SYSTEM\\Setup"}'); Verif 'autre clé refusée' (Test-Path HKLM:\SYSTEM\Setup)
Write-Host '== appareils et mémoire'; $k='HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4D36E965-E325-11CE-BFC1-08002BE10318}'; if(-not (Test-Path $k)){ New-Item $k -Force|Out-Null }; Set-ItemProperty $k UpperFilters ([string[]]@('filtrefantome')) -Type MultiString; Set-ItemProperty $k LowerFilters ([string[]]@('filtrefantome','Null')) -Type MultiString
$script:attente=1500000; $l=Agent @('ADMIN','act|materiel','act|ram','act|usbfond'); Verif 'filtre fantôme enlevé' ($null -eq (Get-ItemProperty $k).UpperFilters); Verif 'vrai filtre gardé' ((@((Get-ItemProperty $k).LowerFilters) -join ',') -eq 'Null'); Remove-ItemProperty $k LowerFilters -EA SilentlyContinue; $m=(bcdedit /enum '{bootmgr}') -join ' '; Write-Host "  $m"; Verif 'test mémoire prêt' ($m -match 'memdiag'); bcdedit /deletevalue '{bootmgr}' bootsequence|Out-Null
$e=@($l|Where-Object{ $_ -match '"detail":"[^"]' }); Verif 'aucune erreur interne' (-not $e.Count)
Write-Host '== logiciels connus de Microsoft'; $w=@(Get-Command winget.exe -EA SilentlyContinue)[0]; if($w){ foreach($i in 'Zoom.Zoom','Microsoft.Teams','VideoLAN.VLC','TheDocumentFoundation.LibreOffice','Mozilla.Firefox.fr','Google.Chrome','Mozilla.Thunderbird.fr','7zip.7zip','Google.EarthPro','Spotify.Spotify','Apple.iTunes','OpenWhisperSystems.Signal','Telegram.TelegramDesktop','Audacity.Audacity','GIMP.GIMP.3','dotPDN.PaintDotNet','Dropbox.Dropbox','Google.GoogleDrive','Malwarebytes.Malwarebytes','calibre.calibre','EclipseAdoptium.Temurin.21.JRE'){ $o=& $w.Source show --id $i --exact --source winget --accept-source-agreements 2>&1; Verif "source de $i" ($LASTEXITCODE -eq 0) }; $l=Agent @('ADMIN','act|winst|{"id":"audacity"}'); Verif 'installation réelle' ("$l" -match '"ok":true') } else { Write-Host 'winget absent ici' }
}
if($partie -eq 'fonds'){
Write-Host '== une réparation complète par sujet, sur des pannes fabriquées'
$h="$env:windir\System32\drivers\etc\hosts"; Add-Content $h "`r`n10.9.9.9 www.google.com`r`n10.1.1.1 monserveur"; $pc='HKLM:\SOFTWARE\Policies\Google\Chrome'; New-Item "$pc\ExtensionInstallForcelist" -Force|Out-Null; Set-ItemProperty $pc HomepageLocation 'http://pub.invalid'; Set-ItemProperty "$pc\ExtensionInstallForcelist" '1' 'aaaa'
$pi='HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'; Set-ItemProperty $pi ProxyEnable 1; Set-ItemProperty $pi ProxyServer '127.0.0.1:9'
$sh=(New-Object -ComObject WScript.Shell).CreateShortcut("$([Environment]::GetFolderPath('Desktop'))\Chrome.lnk"); $sh.TargetPath="$env:ProgramFiles\Google\Chrome\Application\chrome.exe"; $sh.Arguments='http://pub.invalid'; $sh.Save()
$l=Agent @('act|navfond'); $l+=Agent @('ADMIN','act|navfond'); Verif 'site détourné enlevé, le reste gardé' ((Get-Content $h -Raw) -notmatch 'google' -and (Get-Content $h -Raw) -match 'monserveur'); Verif 'page imposée enlevée' ($null -eq (Get-ItemProperty $pc).HomepageLocation -and -not (Test-Path "$pc\ExtensionInstallForcelist")); Verif 'proxy enlevé' ((Get-ItemProperty $pi).ProxyEnable -eq 0); Verif 'raccourci nettoyé' ((New-Object -ComObject WScript.Shell).CreateShortcut("$([Environment]::GetFolderPath('Desktop'))\Chrome.lnk").Arguments -eq '')
Set-Service Dnscache -StartupType Disabled -EA SilentlyContinue; $l=Agent @('act|netfond'); $l+=Agent @('ADMIN','act|netfond'); Verif 'Internet réparé' (@($l|Where-Object{ $_ -like 'act netfond *' })[-1] -match '"ok":true')
New-Item 'HKCU:\Software\Classes\.lnk' -Force|Out-Null; Set-ItemProperty 'HKCU:\Software\Classes\.lnk' '(default)' 'txtfile'; $l=Agent @('act|menufond','act|vign','act|appfond'); Verif 'raccourcis remis' (-not (Test-Path 'HKCU:\Software\Classes\.lnk')); Verif 'menu remis' (@($l|Where-Object{ $_ -like 'act menufond *' }) -match '"ok":true')
$d="$PWD\resultat\Interdit"; New-Item -ItemType Directory $d -Force|Out-Null; 'a'|Set-Content "$d\a.txt"; [void](icacls $d /inheritance:r /grant 'SYSTEM:(OI)(CI)F'); [void](icacls $d /setowner SYSTEM /T); $q='act|droits|{"f":"'+($d -replace '\\','\\')+'"}'; $l=Agent @('ADMIN',$q); $ok=$false; try{ $ok=[bool](Get-Content "$d\a.txt" -EA Stop) }catch{}; Verif 'droits rendus' $ok; $l=Agent @('ADMIN','act|droits|{"f":"C:\\Windows\\System32"}'); Verif 'Windows protégé' ("$l" -match '"ok":false')
$l=Agent @('act|sonfond','act|micfond','act|bluefond','act|clavfond','act|sourisfond','act|ecranfond','act|odfond'); $l+=Agent @('ADMIN','act|sonfond','act|micfond','act|bluefond','act|clavfond','act|sourisfond','act|ecranfond','act|usbfond','act|cd','act|polices','act|majdebit','act|appfond')
$k=@($l|Where-Object{ $_ -match '"detail":"[^"]' }); foreach($x in $k){ Write-Host "  ERREUR $x" }; Verif 'aucune erreur interne' (-not $k.Count)
}
if($partie -eq 'majfond'){
Write-Host '== mises à jour remises à neuf'
$script:attente=2100000
New-Item -ItemType Directory "$env:windir\SoftwareDistribution\Download" -Force|Out-Null; 'x'|Set-Content "$env:windir\SoftwareDistribution\Download\temoin.txt"; Set-Service wuauserv -StartupType Disabled; $l=Agent @('ADMIN','act|majfond'); Verif 'service rallumé' ((Get-CimInstance Win32_Service -Filter "Name='wuauserv'").StartMode -ne 'Disabled'); Verif 'réserve neuve' (-not (Test-Path "$env:windir\SoftwareDistribution\Download\temoin.txt")); Verif 'pas d''erreur interne' ("$l" -notmatch '"detail":"[^"]')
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
$l+=Agent @($f.act|Where-Object{ $_ -notin 'redem','retour','force','desin','winst' }|ForEach-Object{ "act|$_" })
$k=@($l|Where-Object{ $_ -match '"detail"' }); Write-Host "ERREURS INTERNES : $($k.Count) sur $(@($l).Count)"; $k|ForEach-Object{ Write-Host "  ERREUR $_" }
}
if($partie -eq 'tout'){
Write-Host '== tous les réglages, ordres et réparations'
$f=Get-Content app/agent/ui/fait.json -Raw -Encoding UTF8|ConvertFrom-Json
$l=Agent (@('ADMIN')+@($f.reg|ForEach-Object{ "reg|$_" })+@($f.ord|Where-Object{ $_ -notmatch 'teind|edémar|eille|errouill' }|ForEach-Object{ "ord|$_" }))
$l+=Agent (@('ADMIN')+@($f.rep|Where-Object{ $_ -notin 'jours','n_wifi','n_carte','w_fich','w_compl','j_fic','sante' }|ForEach-Object{ "rep|$_" }))
$l+=Agent (@('ADMIN')+@($f.act|Where-Object{ $_ -notin 'redem','sys','maj','office','officeplus','propre','entretien','chk','net','compo','arret','analyse','pil','majfond','winfond','appfond','logi','vlc','java','libre','outlscan','ost','officefond','impfond','impajout','ecranfond','odfond','retour','materiel','ram','majlog','winst','force','desin' }|ForEach-Object{ "act|$_" }))
$k=@($l|Where-Object{ $_ -match '"detail"' }); Write-Host "ERREURS INTERNES : $($k.Count) sur $(@($l).Count)"; $k|ForEach-Object{ Write-Host "  ERREUR $_" }
}
$j="$env:LOCALAPPDATA\AgentVirtuel\journal.txt"; if(Test-Path $j){ Write-Host '== journal'; Get-Content $j -Encoding UTF8|Select-Object -First 120|ForEach-Object{ Write-Host $_ } ; Copy-Item $j resultat\ }
if($rates.Count){ throw "$($rates.Count) raté(s) : $($rates -join ', ')" }; Write-Host 'TOUT EST BON'
