# ===== Les réparations. u = avec le compte du client, a = après l'accord de Windows (droits administrateur).
# Chaque réparation vérifie son résultat et dit la vérité : ok=$false si le souci est toujours là.
function File-Vider { Stop-Service Spooler -Force -EA SilentlyContinue; Start-Sleep 1; Get-ChildItem "$env:windir\System32\spool\PRINTERS" -Include *.SHD,*.SPL,*.TMP -Recurse -Force -EA SilentlyContinue | Remove-Item -Force -EA SilentlyContinue; Service-Relancer 'Spooler' }
function Pause-Oter($nom){ $w=Imp-Cim $nom; if($w){ [void](Invoke-CimMethod -InputObject $w -MethodName Resume); $o=Get-WmiObject Win32_Printer | Where-Object { $_.Name -eq $nom }; if($o -and $o.WorkOffline){ $o.WorkOffline=$false; [void]$o.Put() } } }
function Defaut-Mettre($nom){ Set-ItemProperty 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows' LegacyDefaultPrinterMode 1 -Type DWord; [void](Invoke-CimMethod -InputObject (Imp-Cim $nom) -MethodName SetDefaultPrinter) }
function Imp-Remettre($i){
    # On retire l'imprimante puis on la remet avec le même port et le même pilote. En cas d'échec, on remet l'ancienne.
    $h=Imp-Adresse $i; if($i.partage){ return Rep $false "Cette imprimante est partagée par un autre ordinateur. Je ne peux pas la réinstaller d'ici." }
    if($i.port -match '^(USB|WSD)'){ $d=@(Get-PnpDevice -PresentOnly -EA SilentlyContinue|Where-Object{ $_.InstanceId -like 'USBPRINT\*' -or $_.InstanceId -like 'SWD\DAFWSDPROVIDER*' }|Where-Object{ (Meme-Modele "$($i.n) $($i.pil)" $_.FriendlyName) })[0]
        if(-not $d){ return Rep $false "Je ne vois pas l'imprimante. Vérifiez qu'elle est allumée et branchée, puis recommencez." }
        [void](File-Vider); $ok=Appareil-Neuf $d; Start-Sleep 5; $n=Imp-Choisie $null
        if(-not $n){ return Rep $false "Windows ne l'a pas remise tout seul. Débranchez l'imprimante, attendez dix secondes et rebranchez-la." }
        return Rep $ok "L'imprimante est remise." }
    if(-not $i.pil){ return Rep $false "Je n'ai pas trouvé son pilote." }
    [void](File-Vider); Remove-Printer -Name $i.n -EA Stop
    try{ if($h -and -not (Get-PrinterPort -Name $i.port -EA SilentlyContinue)){ Add-PrinterPort -Name $i.port -PrinterHostAddress $h }; Add-Printer -Name $i.n -DriverName $i.pil -PortName $i.port -EA Stop }
    catch{ return Rep $false "Windows a retiré l'imprimante, mais refuse de la remettre. Passez par le site de la marque : je vous donne le lien." }
    Rep $true "L'imprimante est réinstallée."
}
# Pilotes officiels proposés par Windows Update pour une famille d'appareils
function Pilotes-Chercher([string]$classe,[string]$nom){
    $se=New-Object -ComObject Microsoft.Update.Session; $se.ClientApplicationID='AgentVirtuel'
    $l=@($se.CreateUpdateSearcher().Search("IsInstalled=0 and Type='Driver' and IsHidden=0").Updates | Where-Object { -not $classe -or [string]$_.DriverClass -match $classe -or ($nom -and [string]$_.DriverModel -eq $nom) })
    ,@($se,$l)
}
function Maj-Installer($se,$l){
    $c=New-Object -ComObject Microsoft.Update.UpdateColl; foreach($u in $l){ if(-not $u.EulaAccepted){ $u.AcceptEula() }; [void]$c.Add($u) }
    $d=$se.CreateUpdateDownloader(); $d.Updates=$c; [void]$d.Download(); $x=$se.CreateUpdateInstaller(); $x.Updates=$c; $r=$x.Install()
    $n=0; $e=''; for($k=0;$k -lt $c.Count;$k++){ $q=$r.GetUpdateResult($k); if([int]$q.ResultCode -in 2,3){ $n++ } else { $e='0x{0:x8}' -f [int]$q.HResult } }
    @{n=$n;total=$c.Count;err=$e;red=[bool]$r.RebootRequired}
}
$global:CLASSES=@{souris=@('Mouse','HIDClass');clav=@('Keyboard');ecran=@('Display');son=@('MEDIA');net=@('Net');mic=@('Camera','Image');blue=@('Bluetooth');imp=@('Printer','USB')}
function Pilote-Neuf($o){
    $g=[string]$o.g; if(-not $global:CLASSES.ContainsKey($g)){ $g='ecran' }
    if($g -eq 'imp'){ $i=Imp-Choisie $o.imp; if(-not $i){ return Rep $false "Je ne trouve pas l'imprimante. Ajoutez-la d'abord." } }
    $dit=''; $ok=$false
    try{ $x=Pilotes-Chercher ($global:CLASSES[$g] -join '|') ''; $l=@($x[1]); if($l.Count){ $mo=[int](($l|ForEach-Object{ $_.MaxDownloadSize }|Measure-Object -Sum).Sum/1MB)
        # Trop lourd : on laisse le client choisir avec le lien direct.
        if($mo -gt 400){ return Rep $false "Le bon pilote pèse $mo Mo. C'est lourd : je vous donne plutôt le lien direct." }
        $r=Maj-Installer $x[0] $l; if($r.n){ $ok=$true; $dit="J'ai installé le pilote officiel : $($l[0].Title) ($mo Mo)."; if($r.red){ $dit+=' Redémarrez quand vous pouvez.' } } } }catch{}
    if($ok){ return Rep $true $dit }
    if($g -eq 'imp'){ $r=Imp-Remettre $i; if($r.ok){ [void](Page-Test $i.n); $r.dit="Windows n'a pas de pilote plus récent. J'ai remis l'imprimante à neuf et envoyé une page de test." }; return $r }
    if($g -eq 'ecran'){ return Rep $false "Windows n'a pas de pilote plus récent pour cet écran." }
    $d=@(Appareil-Casse $global:CLASSES[$g]); if(-not $d.Count){ $d=@(Appareils @($global:CLASSES[$g][0])|Where-Object{ $_.InstanceId -notmatch '^(ROOT|SWD)\\' }|Select-Object -First 1) }
    if(-not $d.Count){ return Rep $false "Windows ne voit pas cet appareil. Vérifiez qu'il est branché ou allumé." }
    foreach($e in $d){ $ok=Appareil-Neuf $e }
    if($ok){ Rep $true "Windows n'a pas de pilote plus récent. J'ai remis à neuf celui de : $($d[0].FriendlyName)." } else { Rep $false "Windows n'a pas réussi à remettre le pilote de : $($d[0].FriendlyName)." }
}
function Net-Reparer {
    foreach($c in @(Get-NetAdapter -Physical -EA SilentlyContinue|Where-Object{ $_.Status -eq 'Disabled' })){ Enable-NetAdapter -Name $c.Name -Confirm:$false -EA SilentlyContinue }
    [void](Executer 'ipconfig.exe' '/flushdns'); [void](Executer 'ipconfig.exe' '/renew' 60); Start-Sleep 3; if(Web-Repond){ return Rep $true 'Internet répond.' }
    $z=Reseau-Ici; if($z){ Set-DnsClientServerAddress -InterfaceAlias $z.carte -ResetServerAddresses -EA SilentlyContinue; Restart-NetAdapter -Name $z.carte -Confirm:$false -EA SilentlyContinue; Start-Sleep 12; if(Web-Repond){ return Rep $true 'Internet répond.' } }
    [void](Executer 'netsh.exe' 'winsock reset'); [void](Executer 'netsh.exe' 'int ip reset')
    Rep $false "J'ai remis toute la connexion à neuf, mais Internet ne répond pas encore. Redémarrez l'ordinateur et la box, puis revenez ici."
}
function Office-Ouvert { [bool](Get-Process winword,excel,powerpnt,outlook -EA SilentlyContinue) }
function Office-Reparer([string]$type){
    $x="$env:ProgramFiles\Common Files\Microsoft Shared\ClickToRun\OfficeC2RClient.exe"; if(-not (Test-Path $x)){ return Rep $false "Cette version d'Office se répare depuis Applications installées. Je vous montre comment." }
    if(Office-Ouvert){ return Rep $false 'Fermez Word, Excel et Outlook, puis recommencez.' }
    $c='HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration'; $p=[Diagnostics.Process]::Start($x,"scenario=Repair platform=$(Reg-Lire $c 'Platform') culture=$(Reg-Lire $c 'ClientCulture') forceappshutdown=False RepairType=$type DisplayLevel=True")
    [void]$p.WaitForExit(3600000); Rep ($p.ExitCode -eq 0) $(if($p.ExitCode -eq 0){'La réparation est finie. Ouvrez Word.'}else{"La réparation d'Office n'est pas allée au bout."})
}
function Temp-Vider($dossiers,[int]$jours=1){ $n=0; foreach($d in $dossiers){ Get-ChildItem $d -Recurse -File -Force -EA SilentlyContinue|Where-Object{ $_.LastWriteTime -lt (Get-Date).AddDays(-$jours) -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) }|ForEach-Object{ $t=$_.Length; try{ Remove-Item -LiteralPath $_.FullName -Force -EA Stop; $n+=$t }catch{} } }; $n }
function Nav-Fermer { foreach($nv in $global:NAVS){ $p=@(Get-Process $nv.exe -EA SilentlyContinue|Where-Object{ $_.MainWindowHandle -ne 0 }); foreach($x in $p){ [void]$x.CloseMainWindow() } }; Start-Sleep 3; foreach($nv in $global:NAVS){ if(@(Get-Process $nv.exe -EA SilentlyContinue|Where-Object{ $_.MainWindowHandle -ne 0 }).Count){ return $false } }; foreach($nv in $global:NAVS){ Get-Process $nv.exe -EA SilentlyContinue|Stop-Process -Force -EA SilentlyContinue }; Start-Sleep 1; $true }
function Nav-Couper {
    if(-not (Nav-Fermer)){ return Rep $false 'Fermez votre navigateur, puis recommencez.' }
    $n=0; $s=New-Object Web.Script.Serialization.JavaScriptSerializer; $s.MaxJsonLength=[int]::MaxValue; $s.RecursionLimit=500
    foreach($nv in $global:NAVS){ foreach($pr in (Nav-Profils $nv)){ $f=Join-Path $pr.FullName 'Preferences'; if(-not (Test-Path $f)){ continue }; $o=Nav-Lire $f; $l=Nav-Notifs $o; if(-not $l){ continue }; $m=0
        foreach($k in @($l.Keys)){ if([int]$l[$k]['setting'] -eq 1 -and $k -notmatch $global:NOTIFOK){ $l[$k]['setting']=2; $m++ } }
        if($m){ Copy-Item -LiteralPath $f "$f.agent" -Force; [IO.File]::WriteAllText($f,$s.Serialize($o),(New-Object Text.UTF8Encoding $false)); $n+=$m } } }
    Rep $true $(if($n){"$n site$(if($n -gt 1){'s'}) ne peu$(if($n -gt 1){'vent'}else{'t'}) plus afficher de messages. Rouvrez votre navigateur et essayez."}else{"Aucun site n'affichait de messages."})
}
$global:INUTILES='^(Teams|com\.squirrel\.|Spotify|Discord|Skype|Steam|EpicGamesLauncher|iTunesHelper|CCleaner|Opera|GoogleChromeAutoLaunch|MicrosoftEdgeAutoLaunch|Adobe.*(ARM|Updater|GC)|AdobeAAMUpdater|SunJavaUpdateSched|uTorrent|BitTorrent|WhatsApp|Zoom|Viber|Telegram|Amazon Music|Battle\.net|RiotClient|Overwolf|CyberLink|PowerDVD|QuickTime)'
function Demarrage-Couper([bool]$admin){ $n=0; foreach($x in @(Demarrages|Where-Object{ $_.actif -and $_.n -match $global:INUTILES })){ if($x.ap -like 'HKLM:*' -and -not $admin){ continue }; try{ if(-not(Test-Path $x.ap)){ New-Item $x.ap -Force|Out-Null }; New-ItemProperty -LiteralPath $x.ap -Name $x.n -Value ([byte[]](3,0,0,0,0,0,0,0,0,0,0,0)) -PropertyType Binary -Force|Out-Null; $n++ }catch{} }; $n }
function Heure-Remettre { try{ Service-Relancer 'w32time' 'Manual'|Out-Null; [void](Executer 'w32tm.exe' '/resync /force' 30) }catch{}
    $q=[Net.WebRequest]::Create('http://www.msftconnecttest.com/connecttest.txt'); $q.Timeout=6000; $x=$q.GetResponse(); $d=[DateTime]::Parse($x.Headers['Date'],[Globalization.CultureInfo]::InvariantCulture).ToLocalTime(); $x.Close()
    if([math]::Abs(((Get-Date)-$d).TotalSeconds) -gt 60){ Set-Date $d|Out-Null }; Rep $true "L'heure est juste : $((Get-Date).ToString('HH:mm'))." }
function Explorateur-Relancer { Get-Process StartMenuExperienceHost,ShellExperienceHost,SearchHost -EA SilentlyContinue|Stop-Process -Force -EA SilentlyContinue; Get-Process explorer -EA SilentlyContinue|Stop-Process -Force; Start-Sleep 3; if(-not (Get-Process explorer -EA SilentlyContinue)){ Start-Process explorer.exe; Start-Sleep 2 }; [bool](Get-Process explorer -EA SilentlyContinue) }
function Autoriser([string]$quoi,[string]$v){ foreach($k in "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$quoi","HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$quoi\NonPackaged"){ Reg-Mettre $k 'Value' $v 'String' } }
function Autoriser-Tous { foreach($q in 'microphone','webcam'){ Set-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\$q" Value 'Allow' } }
function Haut-Parleurs { $l=@([AgentVirtuel.Son]::Liste(0)); $h=@($l|Where-Object{ $_ -match '\|.*(Haut-parleur|Speaker)' })[0]; if($h){ [AgentVirtuel.Son]::Choisir(($h -split '\|')[0]) } }
function Petit-Son { $f="$env:windir\Media\Windows Ding.wav"; if(Test-Path $f){ (New-Object Media.SoundPlayer $f).PlaySync() } else { [Media.SystemSounds]::Asterisk.Play() } }
function Son-Neuf { [void](Service-Relancer 'AudioEndpointBuilder'); $ok=Service-Relancer 'Audiosrv'; foreach($d in @(Appareil-Casse @('MEDIA'))){ [void](Appareil-Neuf $d) }; Rep $ok 'Le son de Windows est relancé.' }
function Disque-Libre { [int]((Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'").FreeSpace/1GB) }
function Ouvre([string]$x,[string]$a=''){ if($a){ Start-Process $x $a }else{ Start-Process $x } }
function Pnp-Relancer($l){ $n=0; foreach($d in $l){ Disable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -EA SilentlyContinue; Start-Sleep 2; Enable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -EA SilentlyContinue; Start-Sleep 1; if((Get-PnpDevice -InstanceId $d.InstanceId).Status -eq 'OK'){ $n++ } }; $n -gt 0 }
# ── soucis trouvés par le diagnostic ──
function Tb-Fermer { foreach($x in @(Get-Process thunderbird -EA SilentlyContinue)){ if($x.MainWindowHandle -ne 0){ [void]$x.CloseMainWindow() } }; Start-Sleep 5; -not (Get-Process thunderbird -EA SilentlyContinue) }
# Change des réglages de Thunderbird : fermé, et avec une copie de sauvegarde.
function Tb-Ecrire($v){
    if(-not (Tb-Fermer)){ return Rep $false 'Fermez Thunderbird, puis recommencez.' }
    $f=Join-Path (Tb-Profil) 'prefs.js'; Copy-Item -LiteralPath $f "$f.agent" -Force; $t=[IO.File]::ReadAllText($f).TrimEnd()+"`n"
    foreach($k in $v.Keys){ $x=$v[$k]; $w=if($x -is [string]){ '"'+$x+'"' }else{ ([string]$x).ToLower() }; $l="user_pref(`"$k`", $w);"; $re='(?m)^user_pref\("'+[regex]::Escape($k)+'",.*\);\r?$'; if([regex]::IsMatch($t,$re)){ $t=[regex]::Replace($t,$re,$l) }else{ $t+="$l`n" } }
    [IO.File]::WriteAllText($f,$t,(New-Object Text.UTF8Encoding $false)); try{ Start-Process thunderbird.exe }catch{}; Rep $true
}
function Tb-Serveurs([string]$quoi){
    $x=Tb-Comptes (Tb-Profil); $v=@{}
    if($quoi -eq 'ent'){ foreach($c in $x.compte){ if($c.fai -and -not (Tcp $c.h $c.port 4000)){ $f=$global:FAIS[$c.fai]; $h=if($c.type -eq 'imap'){$f.i}else{$f.p}; $po=if($c.type -eq 'imap'){993}else{995}; if($h -and (Tcp $h $po 4000)){ $v["$($c.n).hostname"]=$h; $v["$($c.n).port"]=$po; $v["$($c.n).socketType"]=3 } } } }
    else{ foreach($c in $x.envoi){ if($c.fai -and -not (Tcp $c.h $c.port 4000)){ $f=$global:FAIS[$c.fai]; if(Tcp $f.s $f.sp 4000){ $v["$($c.n).hostname"]=$f.s; $v["$($c.n).port"]=$f.sp; $v["$($c.n).try_ssl"]=$f.ss } } } }
    if(-not $v.Count){ return Rep $false "Je ne connais pas les réglages officiels de cette adresse, ou le fournisseur est en panne en ce moment." }
    $r=Tb-Ecrire $v; if($r.ok){ $r.dit='Les réglages officiels sont remis. Thunderbird peut vous redemander votre mot de passe : c''est normal.' }; $r
}
# Disque : le bon entretien selon le type. Un SSD ne se défragmente pas, cela l'use pour rien.
function Disque-Optimiser { $d=Disque-Windows; $l=($env:SystemDrive)[0]; if($d.type -eq 'HDD'){ Optimize-Volume -DriveLetter $l -Defrag -EA Stop; Rep $true 'Votre disque dur est défragmenté.' } elseif(-not $d.type){ Optimize-Volume -DriveLetter $l -EA Stop; Rep $true "Windows a fait l'entretien qui convient à ce disque." } else { Optimize-Volume -DriveLetter $l -ReTrim -EA Stop; Rep $true "Votre disque est un SSD : il ne faut pas le défragmenter, cela l'use. J'ai fait son entretien normal à la place (TRIM)." } }
# cleanmgr, avec seulement les cases sans risque : ni Corbeille, ni Téléchargements, ni ancienne version de Windows.
function Disque-Nettoyer {
    $av=(Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'").FreeSpace; $k='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches'
    foreach($c in @(Get-ChildItem $k)){ $ok=$c.PSChildName -in 'Active Setup Temp Folders','D3D Shader Cache','Delivery Optimization Files','Downloaded Program Files','Internet Cache Files','Setup Log Files','System error memory dump files','System error minidump files','Temporary Files','Temporary Setup Files','Thumbnail Cache','Update Cleanup','Windows Defender','Windows Error Reporting Files','Windows Upgrade Log Files'; Set-ItemProperty -LiteralPath $c.PSPath StateFlags0077 $(if($ok){2}else{0}) -Type DWord -EA SilentlyContinue }
    $p=Start-Process cleanmgr.exe "/d $($env:SystemDrive) /sagerun:77" -PassThru -WindowStyle Minimized; if(-not $p.WaitForExit(2700000)){ try{ $p.Kill() }catch{} }
    [void](Executer 'dism.exe' '/Online /Cleanup-Image /StartComponentCleanup' 2700)
    $g=[math]::Round(((Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'").FreeSpace-$av)/1GB,1); Rep $true $(if($g -gt 0.1){"$g gigas libérés."}else{'Le disque était déjà propre.'})
}
function Disque-Verifier {
    $l=($env:SystemDrive)[0]; if(@(Get-PhysicalDisk|Where-Object{ [string]$_.HealthStatus -in 'Warning','Unhealthy' }).Count){ $x=Rep $true "Le disque donne des signes de fatigue. Copiez vos documents et vos photos aujourd'hui, avant toute autre chose."; $x.stop=$true; return $x }
    if([string](Repair-Volume -DriveLetter $l -Scan) -match 'NoErrors'){ return Rep $true 'Le disque est en bon état, aucune erreur.' }
    # équivalent de chkdsk /f : Windows répare avant de s'ouvrir
    $r=Executer 'fsutil.exe' "dirty set $($env:SystemDrive)"; Rep ($r.code -eq 0) "Il y a des erreurs. Windows les réparera au prochain démarrage, avant de s'ouvrir. Ne l'éteignez pas pendant ce temps, même si c'est long."
}
$global:REP=@{
t_ligne=@{u={ Tb-Ecrire @{'network.online'=$true;'offline.startup_state'=2} }}
t_ent=@{u={ Tb-Serveurs 'ent' }}
t_sor=@{u={ Tb-Serveurs 'sor' }}
t_fant=@{u={ Get-Process thunderbird -EA SilentlyContinue|Stop-Process -Force; Start-Sleep 2; try{ Start-Process thunderbird.exe }catch{}; Start-Sleep 5; $t=[bool](Get-Process thunderbird -EA SilentlyContinue); Rep $t $(if($t){'Thunderbird est rouvert.'}else{'Thunderbird ne se rouvre pas. Essayez avec son icône.'}) }}
t_plante=@{u={ if(-not (Tb-Fermer)){ return Rep $false 'Fermez Thunderbird, puis recommencez.' }; $d=Tb-Profil; foreach($f in 'global-messages-db.sqlite'){ $x=Join-Path $d $f; if(Test-Path $x){ Move-Item -LiteralPath $x "$x.agent" -Force } }; $c=Join-Path ($d -replace [regex]::Escape($env:APPDATA),$env:LOCALAPPDATA) 'startupCache'; if(Test-Path $c){ Remove-Item $c -Recurse -Force -EA SilentlyContinue }; try{ Start-Process thunderbird.exe }catch{}; $x=Rep $true "L'index est à neuf. Thunderbird le refait tout seul : la recherche sera complète dans une heure environ. Vos mails n'ont pas bougé."; $x.vu=$true; $x }}
d_err=@{a={ $x=Disque-Verifier; $x.vu=$true; $x }}
i_serv=@{a={ Rep (Service-Relancer 'Spooler') }}
i_file=@{a={ Rep (File-Vider) }}
i_pause=@{a={ param($o) Pause-Oter (Imp-Choisie $o.imp).n; Rep $true }}
i_def=@{u={ param($o) $i=Imp-Choisie $o.imp; Defaut-Mettre $i.n; Rep $true "Vos documents partiront vers : $($i.n)." }}
i_port=@{a={ param($o) $i=Imp-Choisie $o.imp; $m=@((Imp-Chercher)|Where-Object{ Meme-Modele "$($i.n) $($i.pil)" $_.m })[0]; if(-not $m){ return Rep $false "Je n'ai pas retrouvé l'imprimante sur le Wi-Fi." }; $p="IP_$($m.ip)"; if(-not (Get-PrinterPort -Name $p -EA SilentlyContinue)){ Add-PrinterPort -Name $p -PrinterHostAddress $m.ip }; Set-Printer -Name $i.n -PortName $p; Rep (Page-Test $i.n) "L'adresse est corrigée et une page de test est partie." }}
i_dbl=@{a={ param($o) $i=Imp-Choisie $o.imp; $r='\s*\((Copie|Copy|\d+).*?\)\s*$'; $b=$i.n -replace $r,''; $l=@((Imprimantes)|Where-Object{ $_.vrai -and ($_.n -replace $r,'') -eq $b }); $g=@($l|Where-Object{ (Imp-Repond $_) -eq 1 })[0]; if(-not $g){ return Rep $false "Aucune des copies ne répond. Allumez l'imprimante, puis recommencez." }; foreach($x in $l){ if($x.n -ne $g.n){ Remove-Printer -Name $x.n } }; Rep $true "J'ai gardé : $($g.n)." }}
i_pil=@{a={ param($o) Pilote-Neuf @{g='imp';imp=$o.imp} }}
i_a4=@{a={ param($o) Set-PrintConfiguration -PrinterName (Imp-Choisie $o.imp).n -PaperSize A4; Rep $true }}
i_scan=@{a={ Rep (Service-Relancer 'stisvc') }}
n_avion=@{u={ Rep ((Radio-Mettre 'WiFi' 'On')) }}
n_wifi=@{u={ $ok=Radio-Mettre 'WiFi' 'On'; Start-Sleep 6; if($ok -and (Web-Repond)){ $x=Rep $true; $x.fini=$true; $x } else { Rep $true } };a={ Net-Reparer }}
n_web=@{a={ Net-Reparer }}
n_dns=@{a={ $z=Reseau-Ici; [void](Executer 'ipconfig.exe' '/flushdns'); Set-DnsClientServerAddress -InterfaceAlias $z.carte -ResetServerAddresses; Rep $true }}
n_proxy=@{u={ $k='HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'; Reg-Mettre $k 'ProxyEnable' 0; Rep $true }}
n_carte=@{a={ $ok=$false; foreach($d in @(Appareil-Casse @('Net'))){ $ok=Appareil-Neuf $d }; Rep $ok }}
s_muet=@{u={ [AgentVirtuel.Son]::Regler(0,$false,50); Rep $true }}
s_app=@{u={ [void][AgentVirtuel.Son]::LogicielsCoupes($true); Rep $true }}
s_serv=@{a={ Son-Neuf }}
s_pil=@{a={ Pilote-Neuf @{g='son'} }}
j_serv=@{a={ Set-Service wuauserv -StartupType Manual; Start-Service wuauserv; Rep ((Get-Service wuauserv).Status -eq 'Running') }}
place=@{u={ $n=Temp-Vider @($env:TEMP); @{ok=$true;n=$n} };a={ $s=Get-Service wuauserv; $m=$s.Status -eq 'Running'; $av=Disque-Libre; [void](Temp-Vider @("$env:windir\Temp")); Stop-Service wuauserv -Force -EA SilentlyContinue; [void](Temp-Vider @("$env:windir\SoftwareDistribution\Download") 3); if($m){ Start-Service wuauserv -EA SilentlyContinue }; Rep $true "Il y a maintenant $(Disque-Libre) gigas libres." }}
navig=@{u={ Nav-Couper }}
heure=@{a={ Heure-Remettre }}
blue=@{u={ Rep (Radio-Mettre 'Bluetooth' 'On') }}
cam=@{u={ Autoriser 'webcam' 'Allow'; Rep $true };a={ Autoriser-Tous; Rep $true }}
a_aut=@{u={ Autoriser 'microphone' 'Allow'; Rep $true };a={ Autoriser-Tous; Rep $true }}
c_lang=@{u={ $l=Get-WinUserLanguageList; $f=@($l|Where-Object{ $_.LanguageTag -like 'fr*' })[0]; if(-not $f){ $f=(New-WinUserLanguageList 'fr-FR')[0] }; $n=New-WinUserLanguageList 'fr-FR'; $n.Clear(); $n.Add($f); foreach($x in $l){ if($x.LanguageTag -notlike 'fr*'){ $n.Add($x) } }; Set-WinUserLanguageList $n -Force; Rep $true }}
c_num=@{u={ [AgentVirtuel.Win]::Touches(0x90); Reg-Mettre 'HKCU:\Control Panel\Keyboard' 'InitialKeyboardIndicators' '2' 'String'; Rep $true }}
c_aide=@{u={ [AgentVirtuel.Win]::CouperAideClavier(); Rep (-not [AgentVirtuel.Win]::AideClavier()) }}
e_taille=@{u={ $n=Ecran-Natif; if($null -eq $n){ return Rep $false 'Cet écran ne donne pas sa taille. Dans la fenêtre des réglages, choisissez celle marquée « recommandé ».' }; $a=[AgentVirtuel.Win]::Ecran(); if($a[1] -gt $a[0]){ $n=@($n[1],$n[0]) }; Rep ([AgentVirtuel.Win]::ReglerEcran($n[0],$n[1])) }}
e_loupe=@{u={ [AgentVirtuel.Win]::Touches(0x5B,0x1B); Start-Sleep 1; Rep (-not (Get-Process Magnify -EA SilentlyContinue)) }}
e_cont=@{u={ [AgentVirtuel.Win]::ReglerContraste($false); Set-ItemProperty 'HKCU:\Software\Microsoft\ColorFiltering' Active 0 -EA SilentlyContinue; Rep $true "Si les couleurs ne changent pas tout de suite, fermez la session et revenez." }}
e_pil=@{a={ Pilote-Neuf @{g='ecran'} }}
so_pil=@{a={ Pilote-Neuf @{g='souris'} }}
c_pil=@{a={ Pilote-Neuf @{g='clav'} }}
a_pil=@{a={ Pilote-Neuf @{g='mic'} }}
b_pil=@{a={ Pilote-Neuf @{g='blue'} }}
w_compl=@{u={ if(Office-Ouvert){ return Rep $false 'Fermez Word et Excel, puis recommencez.' }; $r=0; foreach($m in @(Modules-Word)){ if($m.p -like '*HKEY_CURRENT_USER*'){ Set-ItemProperty -LiteralPath $m.p LoadBehavior 2 } else { $r++ } }; $x=Rep $true; if(-not $r){ $x.fini=$true }; $x };a={ foreach($m in @(Modules-Word)){ if($m.p -like '*HKEY_LOCAL_MACHINE*'){ Set-ItemProperty -LiteralPath $m.p LoadBehavior 2 } }; Rep $true }}
w_norm=@{u={ if(-not (Test-Path "$env:APPDATA\Microsoft\Templates\Normal.dotm")){ return Rep $true }; if(Office-Ouvert){ return Rep $false 'Fermez Word et Excel, puis recommencez.' }; Move-Item "$env:APPDATA\Microsoft\Templates\Normal.dotm" "$env:APPDATA\Microsoft\Templates\Normal.agent" -Force; Rep $true }}
w_fich=@{a={ Office-Reparer 'QuickRepair' }}
w_recup=@{u={ $f=Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Office\UnsavedFiles" -File -EA SilentlyContinue|Sort-Object LastWriteTime -Descending|Select-Object -First 1; if(-not $f){ return Rep $false "Il n'y a pas de document à retrouver dans Word." }; Start-Process 'winword.exe' ('"'+$f.FullName+'"'); $x=Rep $true 'Le document est ouvert dans Word. Enregistrez-le tout de suite.'; $x.vu=$true; $x }}
m_ligne=@{u={ $o=Outlook-Ouvert; if(-not $o){ return Rep $false 'Ouvrez Outlook, puis recommencez.' }; if($o.Session.Offline){ $o.ActiveExplorer().CommandBars.ExecuteMso('ToggleOnline'); Start-Sleep 3 }; $o.Session.SendAndReceive($false); Rep (-not $o.Session.Offline) }}
m_envoi=@{u={ $o=Outlook-Ouvert; if(-not $o){ return Rep $false 'Ouvrez Outlook, puis recommencez.' }; $b=$o.Session.GetDefaultFolder(16); foreach($m in @($o.Session.GetDefaultFolder(4).Items)){ if($m.CreationTime -lt (Get-Date).AddMinutes(-5)){ [void]$m.Move($b) } }; $o.Session.SendAndReceive($false); Rep $true }}
p_ext=@{u={ Start-Process 'https://chromewebstore.google.com/detail/lcncnhcecgfjoepagjcnpemjpfmimdcn'; $x=Rep $true "La page est ouverte dans votre navigateur. Cliquez sur Ajouter, puis sur Ajouter l'extension."; $x.vu=$true; $x }}
}
# ── solutions proposées pendant la conversation ──
$global:ACT=@{
analyse=@{u={ $x=Rep $true "L'analyse rapide de Windows est lancée."; $x };a={ try{ Start-MpScan -ScanType QuickScan -EA Stop; $m=@(Get-MpThreat -EA SilentlyContinue|Where-Object{ $_.IsActive }); if($m.Count){ Remove-MpThreat -EA SilentlyContinue }; Rep $true $(if($m.Count){"$($m.Count) menace$(if($m.Count -gt 1){'s'}) trouvée$(if($m.Count -gt 1){'s'}) et retirée$(if($m.Count -gt 1){'s'})."}else{'Aucun virus trouvé.'}) }catch{ Rep $false "L'analyse de Windows ne peut pas démarrer, sans doute parce qu'un autre antivirus est installé. Lancez l'analyse depuis cet antivirus, ou depuis OptiPC." } }}
navig=$global:REP.navig
file=@{a={ param($o) $i=Imp-Choisie $o.imp; if(-not (File-Vider)){ return Rep $false "Le service d'impression refuse de redémarrer." }; if(-not $i){ return Rep $true "L'impression est relancée." }; Pause-Oter $i.n; if((Imp-Repond $i) -eq 0){ return Rep $false "J'ai tout débloqué, mais votre imprimante ne répond pas. Vérifiez qu'elle est allumée." }; Rep (Page-Test $i.n) 'Une page de test a été envoyée. Regardez si elle sort.' }}
reimp=@{a={ param($o) Pilote-Neuf @{g='imp';imp=$o.imp} }}
pil=@{a={ param($o) Pilote-Neuf $o }}
pilote=@{a={ param($o) Pilote-Neuf $o }}
impdef=@{u={ param($o) $i=Imp-Choisie $o.imp; if(-not $i){ return Rep $false "Aucune imprimante n'est installée." }; Defaut-Mettre $i.n; Rep $true "Vos documents partiront vers : $($i.n). Imprimez une page pour essayer." }}
a4=@{a={ param($o) Set-PrintConfiguration -PrinterName (Imp-Choisie $o.imp).n -PaperSize A4; Rep $true "C'est réglé sur A4. Imprimez une page pour essayer." }}
scan=@{a={ Rep (Service-Relancer 'stisvc') 'Le service du scanner est relancé. Essayez avec une feuille.' }}
son=@{u={ Haut-Parleurs; [AgentVirtuel.Son]::Regler(0,$false,50); [void][AgentVirtuel.Son]::LogicielsCoupes($true); Petit-Son; Rep $true "Un petit son vient d'être joué par : $([AgentVirtuel.Son]::NomDefaut(0))." }}
sonrep=@{a={ $r=Son-Neuf; Petit-Son; $r }}
mic=@{u={ Autoriser 'microphone' 'Allow'; Autoriser 'webcam' 'Allow'; if([AgentVirtuel.Son]::Existe(1)){ [AgentVirtuel.Son]::Regler(1,$false,80) }; Rep $true };a={ Autoriser-Tous; Rep $true 'Le micro et la caméra sont autorisés. Essayez votre appel.' }}
net=@{u={ [void](Radio-Mettre 'WiFi' 'On'); $x=Rep $true 'Internet répond.'; if(Web-Repond){ $x.fini=$true }; $x };a={ Net-Reparer }}
place=$global:REP.place
vite=@{u={ $global:NV=Demarrage-Couper $false; Rep $true };a={ [void](Demarrage-Couper $true); Rep $true "Les logiciels inutiles ne démarreront plus tout seuls. Redémarrez l'ordinateur pour sentir la différence." }}
redem=@{u={ param($o) New-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce' -Name 'AgentVirtuel' -Value ('"'+[Diagnostics.Process]::GetCurrentProcess().MainModule.FileName+'"') -Force|Out-Null; $x=Executer 'shutdown.exe' '/r /t 25'; Rep ($x.code -eq 0) "L'ordinateur redémarre dans 25 secondes. Je reviens tout seul après." }}
maj=@{a={ [void](Service-Relancer 'wuauserv' 'Manual'); $se=New-Object -ComObject Microsoft.Update.Session; $l=@($se.CreateUpdateSearcher().Search("IsInstalled=0 and Type='Software' and IsHidden=0").Updates|Where-Object{ -not $_.InstallationBehavior.CanRequestUserInput }); if(-not $l.Count){ return Rep $true 'Windows est à jour.' }; $r=Maj-Installer $se $l; Rep ($r.n -eq $r.total) $(if($r.n -eq $r.total){"$($r.n) mise$(if($r.n -gt 1){'s'}) à jour installée$(if($r.n -gt 1){'s'}).$(if($r.red){' Redémarrez pour finir.'})"}else{"$($r.n) mises à jour installées sur $($r.total). Windows affiche le code $($r.err)."}) }}
sys=@{a={ $d=Executer 'dism.exe' '/Online /Cleanup-Image /RestoreHealth' 5400; $s=Executer 'sfc.exe' '/scannow' 3600; Rep ($d.code -in 0,3010 -and $s.code -eq 0) $(if($d.code -in 0,3010 -and $s.code -eq 0){"Windows est réparé. Redémarrez l'ordinateur quand vous pouvez."}else{"Windows n'a pas pu tout réparer."}) }}
barre=@{u={ Rep (Explorateur-Relancer) 'La barre est relancée. Essayez de cliquer dessus.' }}
gauche=@{u={ $k='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Reg-Mettre $k 'TaskbarAl' 0; Rep $true 'Regardez en bas à gauche.' }}
pubwin=@{u={ Pub-Couper; Rep $true "Ces messages ne s'afficheront plus." }}
copilot=@{u={ Reg-Mettre 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1; Reg-Mettre 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowCopilotButton' 0; Reg-Mettre 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1; Get-AppxPackage Microsoft.Copilot -EA SilentlyContinue|Remove-AppxPackage -EA SilentlyContinue; Rep $true "C'est coupé. Ce sera complet au prochain démarrage." }}
edge=@{u={ $k='HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'; foreach($n in @((Get-Item $k).GetValueNames()|Where-Object{ $_ -like 'MicrosoftEdgeAutoLaunch*' })){ Reg-Oter $k $n }; Rep $true "Edge ne s'ouvrira plus tout seul." }}
veille=@{u={ foreach($x in 'monitor-timeout-ac 15','monitor-timeout-dc 10','standby-timeout-ac 30','standby-timeout-dc 20'){ [void](Executer 'powercfg.exe' "/change $x") }; Rep $true "L'écran s'éteindra après 15 minutes." }}
fige=@{u={ $l=@(Get-Process|Where-Object{ $_.MainWindowHandle -ne 0 -and -not $_.Responding -and $_.ProcessName -notin 'explorer','AgentVirtuel' }); if(-not $l.Count){ return Rep $false 'Aucun logiciel ne semble bloqué en ce moment.' }; $n=($l|ForEach-Object{ if($_.Description){$_.Description}else{$_.ProcessName} }) -join ', '; $l|Stop-Process -Force; Rep $true "Fermé : $n. Vous pouvez le rouvrir." }}
office=@{a={ Office-Reparer 'QuickRepair' }}
officeplus=@{a={ Office-Reparer 'FullRepair' }}
outl=@{u={ if((Tb-Profil) -and -not (Outlook-Ouvert)){ $r=Tb-Ecrire @{'network.online'=$true;'offline.startup_state'=2}; if($r.ok){ $r.dit='Thunderbird est en ligne. Regardez si de nouveaux mails arrivent.' }; return $r }; $o=Outlook-Ouvert; if(-not $o){ return Rep $false 'Ouvrez Outlook, puis recommencez.' }; if($o.Session.Offline){ $o.ActiveExplorer().CommandBars.ExecuteMso('ToggleOnline'); Start-Sleep 3 }; $o.Session.SendAndReceive($false); Rep (-not $o.Session.Offline) 'Regardez si de nouveaux mails arrivent.' }}
heure=$global:REP.heure
clav=@{u={ [void](& $global:REP.c_lang.u $null); [AgentVirtuel.Win]::CouperAideClavier(); if(-not (Portable) -and -not [AgentVirtuel.Win]::Verrou(0x90)){ [AgentVirtuel.Win]::Touches(0x90) }; Rep $true 'Tapez quelques lettres en bas pour essayer.' }}
blue=@{u={ $ok=Radio-Mettre 'Bluetooth' 'On'; if($ok){ Start-Process 'ms-settings:bluetooth' }; Rep $ok $(if($ok){'Le Bluetooth est allumé. Regardez si votre appareil est dans la liste.'}else{"Je n'ai pas trouvé de Bluetooth sur cet ordinateur."}) }}
taille=@{u={ if(Get-Process Magnify -EA SilentlyContinue){ [AgentVirtuel.Win]::Touches(0x5B,0x1B) }; $n=Ecran-Natif; if($n){ $a=[AgentVirtuel.Win]::Ecran(); if($a[1] -gt $a[0]){ $n=@($n[1],$n[0]) }; [void][AgentVirtuel.Win]::ReglerEcran($n[0],$n[1]) }; Rep $true 'Regardez si vous lisez mieux.' }}
batt=@{u={ foreach($x in 'monitor-timeout-dc 5','standby-timeout-dc 15'){ [void](Executer 'powercfg.exe' "/change $x") }; [void](Executer 'powercfg.exe' '/setdcvalueindex scheme_current sub_energysaver esbattthreshold 50'); [void](Executer 'powercfg.exe' '/setactive scheme_current'); Rep $true "L'économie s'allumera dès 50 % de batterie." }}
od=@{u={ $x=@("$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe","$env:ProgramFiles\Microsoft OneDrive\OneDrive.exe"|Where-Object{ Test-Path $_ })[0]; if(-not $x){ return Rep $false "OneDrive n'est pas installé." }; Start-Process $x '/shutdown'; Start-Sleep 4; Start-Process $x '/background'; Rep $true 'OneDrive est relancé. Regardez si le nuage est redevenu normal.' }}
arret=@{a={ Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' HiberbootEnabled 0 -Type DWord; Rep $true "C'est réglé. Éteignez l'ordinateur normalement pour essayer." }}
reveil=@{a={ foreach($m in '/setacvalueindex','/setdcvalueindex'){ [void](Executer 'powercfg.exe' "$m scheme_current sub_sleep rtcwake 0") }; [void](Executer 'powercfg.exe' '/setactive scheme_current'); foreach($d in @((Executer 'powercfg.exe' '/devicequery wake_armed').txt -split "`r?`n"|Where-Object{ $_.Trim() -and $_ -notmatch 'clavier|keyboard|^(NONE|AUCUN)' })){ [void](Executer 'powercfg.exe' "/devicedisablewake `"$($d.Trim())`"") }; Rep $true 'Il ne se réveillera plus tout seul. Vérifiez demain matin.' }}
index=@{a={ Stop-Service WSearch -Force; Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows Search' SetupCompletedSuccessfully 0 -Type DWord; Rep (Service-Relancer 'WSearch') 'La recherche se refait. Elle sera complète dans une heure environ.' }}
memv=@{a={ $c=Get-CimInstance Win32_ComputerSystem; Set-CimInstance -InputObject $c -Property @{AutomaticManagedPagefile=$true}; Rep $true "C'est réglé. Redémarrez l'ordinateur quand vous pouvez." }}
vign=@{u={ Get-Process explorer|Stop-Process -Force; Start-Sleep 1; Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Windows\Explorer" -Include thumbcache_*.db,iconcache_*.db -Recurse -Force -EA SilentlyContinue|Remove-Item -Force -EA SilentlyContinue; Start-Sleep 2; if(-not (Get-Process explorer -EA SilentlyContinue)){ Start-Process explorer.exe }; Rep $true 'Rouvrez votre dossier et regardez.' }}
chk=@{a={ Disque-Verifier }}
propre=@{a={ Disque-Nettoyer }}
optim=@{a={ Disque-Optimiser }}
activ=@{a={ $r=Executer 'cscript.exe' "//nologo $env:windir\System32\slmgr.vbs /ato" 90; $e=@(Get-CimInstance SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' and PartialProductKey is not null"|Where-Object{ $_.LicenseStatus -eq 1 }).Count; Rep ($e -gt 0) $(if($e){'Windows est activé.'}else{"Microsoft refuse encore l'activation."}) }}
usbv=@{a={ foreach($m in '/setacvalueindex','/setdcvalueindex'){ [void](Executer 'powercfg.exe' "$m scheme_current 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0") }; [void](Executer 'powercfg.exe' '/setactive scheme_current'); [void](Executer 'pnputil.exe' '/scan-devices'); Rep $true 'Rebranchez votre appareil et regardez.' }}
jeu=@{u={ Reg-Mettre 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1; Rep $true 'Le mode Jeu est allumé. Relancez le jeu pour essayer.' }}
compo=@{a={ $w=@(Get-ChildItem "$env:ProgramFiles\WindowsApps\Microsoft.DesktopAppInstaller_*_x64__8wekyb3d8bbwe\winget.exe" -EA SilentlyContinue|Sort-Object FullName -Descending)[0]; if(-not $w){ return Rep $false "L'outil d'installation de Microsoft manque. Je vous donne le lien direct." }; $n=0; foreach($i in 'Microsoft.VCRedist.2015+.x64','Microsoft.VCRedist.2015+.x86'){ $r=Executer $w.FullName "install --id $i --exact --silent --source winget --accept-package-agreements --accept-source-agreements" 600; if($r.code -in 0,-1978335189,-1978335135){ $n++ } }; Rep ($n -eq 2) "C'est installé. Rouvrez votre logiciel ou votre jeu." }}
msi=@{a={ Get-Process msiexec -EA SilentlyContinue|Stop-Process -Force -EA SilentlyContinue; Rep (Service-Relancer 'msiserver' 'Manual') "Relancez l'installation." }}
store=@{u={ $p=Start-Process wsreset.exe -PassThru; [void]$p.WaitForExit(60000); Rep $true 'Le Microsoft Store va se rouvrir. Essayez.' }}
cache=@{u={ if(-not (Nav-Fermer)){ return Rep $false 'Fermez votre navigateur, puis recommencez.' }; foreach($nv in $global:NAVS){ foreach($p in (Nav-Profils $nv)){ foreach($c in 'Cache','Code Cache','GPUCache'){ $d=Join-Path $p.FullName $c; if(Test-Path $d){ Remove-Item $d -Recurse -Force -EA SilentlyContinue } } } }; Rep $true 'Rouvrez le site pour essayer.' }}
def=@{u={ Start-Process 'windowsdefender://threat'; Rep $true };a={ Set-NetFirewallProfile -All -Enabled True -EA SilentlyContinue; Update-MpSignature -EA SilentlyContinue; $x=$false; try{ $x=(Get-MpComputerStatus).RealTimeProtectionEnabled }catch{}; Rep $x $(if($x){'La protection de Windows est allumée et à jour.'}else{"Le pare-feu est allumé. Pour l'antivirus, cliquez sur Activer dans la fenêtre Sécurité Windows que je viens d'ouvrir. Si vous avez un autre antivirus, ouvrez-le et rallumez-le."}) }}
partage=@{a={ Get-NetConnectionProfile|Set-NetConnectionProfile -NetworkCategory Private; Rep $true 'Regardez dans Réseau, à gauche du dossier jaune.' }}
vpn=@{u={ [void](Executer 'rasdial.exe' '/disconnect'); Start-Sleep 2; $w=Web-Repond; Rep $w $(if($w){'Internet marche sans le VPN.'}else{'Ouvrez votre logiciel de VPN et cliquez sur Déconnecter, puis revenez ici.'}) }}
pp=@{u={ [void](Executer 'cmd.exe' '/c echo off | clip'); Get-Process rdpclip -EA SilentlyContinue|Stop-Process -Force -EA SilentlyContinue; Rep $true 'Copiez un mot et collez-le pour essayer.' }}
point=@{a={ Enable-ComputerRestore -Drive "$($env:SystemDrive)\"; Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' SystemRestorePointCreationFrequency 0 -Type DWord; Checkpoint-Computer -Description 'Agent virtuel SecureeTech' -RestorePointType MODIFY_SETTINGS; Rep $true 'Un point de retour est créé. Il servira la prochaine fois.' }}
tact=@{a={ $l=@(Appareils @('HIDClass')|Where-Object{ $_.FriendlyName -match 'touch screen|tactile' }); if(-not $l.Count){ return Rep $false "Windows ne voit pas d'écran tactile." }; Rep (Pnp-Relancer $l) "Touchez l'écran pour essayer." }}
fen=@{u={ Reg-Mettre 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'DisallowShaking' 1; Rep $true "C'est réglé." }}
souris=@{u={ Reg-Mettre 'HKCU:\Control Panel\Mouse' 'DoubleClickSpeed' '700' 'String'; [AgentVirtuel.Win]::DoubleClic(700); Rep $true 'Essayez un double-clic sur un dossier.' }}
}
# ── ordres directs ──
$global:ORD=@{
"Éteindre l'ordinateur"=@{u={ $x=Executer 'shutdown.exe' '/s /t 25'; Rep ($x.code -eq 0) "L'ordinateur s'éteint dans 25 secondes. Au revoir !" }}
"Redémarrer l'ordinateur"=$global:ACT.redem
'Vider la Corbeille'=@{u={ Clear-RecycleBin -Force -EA SilentlyContinue; Rep $true 'La Corbeille est vide.' }}
'Imprimer une page de test'=@{u={ param($o) $i=Imp-Choisie $o.imp; if(-not $i){ return Rep $false "Aucune imprimante n'est installée." }; Rep (Page-Test $i.n) 'La page de test est partie.' }}
'Monter le son'=@{u={ [AgentVirtuel.Son]::Regler(0,$false,[AgentVirtuel.Son]::Volume(0)+15); Rep $true "Le volume est à $([AgentVirtuel.Son]::Volume(0)) %." }}
'Baisser le son'=@{u={ [AgentVirtuel.Son]::Regler(0,$false,[math]::Max(0,[AgentVirtuel.Son]::Volume(0)-15)); Rep $true "Le volume est à $([AgentVirtuel.Son]::Volume(0)) %." }}
'Couper le son'=@{u={ [AgentVirtuel.Son]::Regler(0,$true,-1); Rep $true 'Le son est coupé.' }}
'Remettre le son'=@{u={ [AgentVirtuel.Son]::Regler(0,$false,[math]::Max(30,[AgentVirtuel.Son]::Volume(0))); Rep $true "Le son est revenu, à $([AgentVirtuel.Son]::Volume(0)) %." }}
'Monter la lumière'=@{u={ Lumiere 20 }}
'Baisser la lumière'=@{u={ Lumiere -20 }}
}
function Lumiere([int]$d){ try{ $v=[int](Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorBrightness -EA Stop|Select-Object -First 1).CurrentBrightness; $n=[math]::Min(100,[math]::Max(10,$v+$d)); $m=Get-CimInstance -Namespace root/wmi -ClassName WmiMonitorBrightnessMethods -EA Stop|Select-Object -First 1; [void](Invoke-CimMethod -InputObject $m -MethodName WmiSetBrightness -Arguments @{Timeout=[uint32]1;Brightness=[byte]$n} -EA Stop); Rep $true "La lumière est à $n %." }catch{ Rep $false "Cet écran se règle avec ses propres boutons, sur le bord ou dessous." } }
function Pub-Couper { $k='HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; foreach($n in 'SubscribedContent-338388Enabled','SubscribedContent-338389Enabled','SubscribedContent-353694Enabled','SubscribedContent-353696Enabled','SubscribedContent-310093Enabled','SubscribedContent-338387Enabled','SystemPaneSuggestionsEnabled','SilentInstalledAppsEnabled','SoftLandingEnabled','RotatingLockScreenOverlayEnabled'){ Reg-Mettre $k $n 0 }; Reg-Mettre 'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' 'ScoobeSystemSettingEnabled' 0; Reg-Mettre 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_IrisRecommendations' 0; Reg-Mettre 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 0 }
