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
