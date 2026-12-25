# ===== Les contrôles : ils lisent, ils ne changent rien.
# vu = points réellement contrôlés, ko = points à régler, txt = explication lue sur ce PC, le reste = valeurs affichées
$global:LIRE = @{
base = {
    $o = Get-CimInstance Win32_OperatingSystem; $cv='HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'; $vu=@('place','jours','lance','l_mem'); $ko=@(); $txt=@{}
    $n = if([int]$o.BuildNumber -ge 22000){'Windows 11'}else{'Windows 10'}
    $c = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$($env:SystemDrive)'"
    $r = @{win="$n, version $(Reg-Lire $cv 'DisplayVersion')";jours=[int]((Get-Date)-$o.LastBootUpTime).TotalDays;libre=[int]($c.FreeSpace/1GB);total=[int]($c.Size/1GB)}
    $t=0; foreach($d in $env:TEMP,"$env:windir\Temp","$env:windir\SoftwareDistribution\Download"){ try{ $t += (Get-ChildItem $d -Recurse -File -Force -EA SilentlyContinue | Where-Object { $_.LastWriteTime -lt (Get-Date).AddDays(-1) } | Measure-Object Length -Sum).Sum }catch{} }; $r.temp=[math]::Round($t/1GB,1)
    $r.mem=[int](100*(1-$o.FreePhysicalMemory/$o.TotalVisibleMemorySize)); $r.cpu=[int](Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average
    try{ $r.dsk=[int][math]::Min(100,(Get-CimInstance Win32_PerfFormattedData_PerfDisk_PhysicalDisk -Filter "Name='_Total'").PercentDiskTime) }catch{ $r.dsk=0 }
    $r.lance = @(Demarrages | Where-Object { $_.actif }).Count
    try{ $d=@(Get-PhysicalDisk -EA Stop); if($d.Count){ $vu+='sante'; $r.disqueOK=[int](-not @($d|Where-Object{ [string]$_.HealthStatus -in 'Warning','Unhealthy' }).Count) } }catch{}
    try{ $a=@(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -EA Stop); if($a.Count){ $vu+='av'; $r.av=[int]([bool]@($a|Where-Object{ ($_.productState -band 0x1000) -ne 0 }).Count) } }catch{}
    try{ $q=[Net.WebRequest]::Create('http://www.msftconnecttest.com/connecttest.txt'); $q.Timeout=4000; $x=$q.GetResponse(); $e=[math]::Abs(([DateTime]::UtcNow-[DateTime]::Parse($x.Headers['Date'],[Globalization.CultureInfo]::InvariantCulture).ToUniversalTime()).TotalSeconds); $x.Close(); $vu+='heure'; $r.heure=[int]($e -lt 150) }catch{}
    $pl=@(Bureau-Parti | Where-Object { $_.TimeCreated -gt (Get-Date).AddDays(-7) } | Group-Object { [string]$_.Properties[0].Value } | Sort-Object Count -Descending)
    $vu+='logs'; $r.logs=1; if($pl.Count -and $pl[0].Count -ge 3){ $r.logs=0; $txt.logs=@{t="Un logiciel plante souvent : $($pl[0].Name)";d="Il s'est arrêté $($pl[0].Count) fois cette semaine."} }
    if(Get-Process explorer -EA SilentlyContinue){ $vu+='barre'; $r.barre=1 }
    $r.vu=$vu; $r.ko=$ko; $r.txt=$txt; $r
}
imp = { param($q)
    $v=@((Imprimantes)|Where-Object{$_.vrai}); $i=Imp-Choisie $q.imp; $vu=@('i_inst'); $ko=@(); $txt=@{}
    if(-not $i){ return @{impr=$null;vu=$vu;ko=$ko} }
    $r=@{n=$i.n;m=(Imp-Marque "$($i.n) $($i.pil)");file=0;pause=0;service=1;vue=1}; $vu+='i_serv','i_def'
    if((Get-Service Spooler).Status -ne 'Running'){ $r.service=0; $ko+='i_serv' }
    if(-not $i.def){ $ko+='i_def'; $d=@((Imprimantes)|Where-Object{$_.def})[0]; if($d -and -not $d.vrai){ $txt.i_def=@{t="Vos documents partent vers une mauvaise imprimante";d="Windows a choisi « $($d.n) ». Il fabrique un fichier au lieu d'imprimer."} } elseif($d){ $ko=@($ko|Where-Object{$_ -ne 'i_def'}) } else { $txt.i_def=@{t="Aucune imprimante n'est choisie";d="Windows ne sait pas vers laquelle envoyer vos documents."} } }
    $e=Imp-Repond $i; if($e -ge 0){ $vu+='i_vue' }
    if($e -eq 0){ $r.vue=0
        if(Imp-Adresse $i){ $m=@((Imp-Chercher)|Where-Object{ Meme-Modele "$($i.n) $($i.pil)" $_.m })[0]; if($m){ $r.vue=1; $r.ip=$m.ip; $vu+='i_port'; $ko+='i_port' } } }
    elseif($e -eq 1 -and (Imp-Adresse $i)){ $vu+='i_port','i_wifi' }
    if($r.service){
        try{ $j=@(Get-PrintJob -PrinterName $i.n -EA Stop | Where-Object { $_.SubmittedTime -lt (Get-Date).AddMinutes(-2) -or [string]$_.JobStatus -match 'Error|Blocked|UserIntervention|Offline|PaperOut' }); $vu+='i_file'; $r.file=$j.Count }catch{}
        try{ $w=Imp-Cim $i.n; $vu+='i_pause'; $r.pause=[int](($w.PrinterState -band 1) -or ($w.WorkOffline -and $e -eq 1)) }catch{}
        try{ $c=Get-PrintConfiguration -PrinterName $i.n -EA Stop; if($c.PaperSize){ $vu+='i_a4'; if([string]$c.PaperSize -eq 'Letter'){ $ko+='i_a4' } } }catch{}
    }
    $base=$i.n -replace '\s*\((Copie|Copy|\d+).*?\)\s*$',''
    $vu+='i_dbl'; if(@($v|Where-Object{ ($_.n -replace '\s*\((Copie|Copy|\d+).*?\)\s*$','') -eq $base }).Count -gt 1){ $ko+='i_dbl' }
    if($i.pil){ $vu+='i_pil'; $pd=@(Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Print\Environments' -EA SilentlyContinue|ForEach-Object{ Get-ChildItem "$($_.PSPath)\Drivers" -Recurse -Depth 1 -EA SilentlyContinue }|Where-Object{ $_.PSChildName -eq $i.pil }); if(-not $pd.Count){ $ko+='i_pil' } }
    if(@(Appareils @('Image')).Count){ $s=Get-CimInstance Win32_Service -Filter "Name='stisvc'"; $vu+='i_scan'; if($s.StartMode -eq 'Disabled'){ $ko+='i_scan' } }
    @{impr=$r;vu=$vu;ko=$ko;txt=$txt}
}
net = {
    $vu=@('n_avion','n_web'); $ko=@(); $txt=@{}; $r=@{wifi=1;box=1;web=[int](Web-Repond)}
    $cable=@(Get-NetAdapter -Physical -EA SilentlyContinue|Where-Object{ $_.Status -eq 'Up' -and [string]$_.PhysicalMediaType -notmatch '802.11' }).Count
    $wf=@(Get-NetAdapter -Physical -EA SilentlyContinue|Where-Object{ [string]$_.PhysicalMediaType -match '802.11' })
    if((Reg-Lire 'HKLM:\SYSTEM\CurrentControlSet\Control\RadioManagement\SystemRadioState' '(default)') -eq 1 -and -not $r.web){ $ko+='n_avion' }
    if($wf.Count){ $vu+='n_wifi','n_carte'; if(-not $cable -and (($wf[0].Status -eq 'Disabled') -or (Radio-Etat 'WiFi') -eq 'Off')){ $r.wifi=0 } }
    if(@(Appareil-Casse @('Net')).Count){ $ko+='n_carte'; if($vu -notcontains 'n_carte'){ $vu+='n_carte' } }
    $z=Reseau-Ici; $vu+='n_box'
    if($r.web){ $r.box=1 } elseif(-not $z){ $r.box=0 } else { $p=New-Object Net.NetworkInformation.Ping; $r.box=0; foreach($k in 1..2){ try{ if([string]$p.Send($z.box,1500).Status -eq 'Success'){ $r.box=1 } }catch{} }; if(-not $r.box -and ((Tcp $z.box 80) -or (Tcp $z.box 443))){ $r.box=1 } }
    if($r.web){
        $s=(Executer 'netsh.exe' 'wlan show interfaces' 10).txt; if(-not $cable -and $s -match ':\s*(\d{1,3})\s*%'){ $vu+='n_sig'; if([int]$Matches[1] -lt 35){ $ko+='n_sig'; $txt.n_sig=@{t='Le Wi-Fi est très faible';d="Sa force est de $($Matches[1]) %. L'ordinateur est trop loin de la box, ou un mur les sépare."} } }
        $vu+='n_dns'; [Bouee.Win]::ViderDns(); $m=[Diagnostics.Stopwatch]::StartNew(); $f=0; foreach($h in 'www.service-public.fr','www.wikipedia.org','www.google.fr'){ try{ [void][Net.Dns]::GetHostAddresses($h) }catch{ $f++ } }; if($f -or $m.ElapsedMilliseconds -gt 4500){ $ko+='n_dns' }
    }
    $k='HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'; $vu+='n_proxy'
    if((Reg-Lire $k 'ProxyEnable') -eq 1 -and (-not $r.web -or [string](Reg-Lire $k 'ProxyServer') -match '127\.0\.0\.1|localhost')){ $ko+='n_proxy' }
    $vp=@(Get-NetAdapter -EA SilentlyContinue|Where-Object{ $_.Status -eq 'Up' -and $_.InterfaceDescription -match 'TAP-|WireGuard|Wintun|OpenVPN|NordLynx|VPN' }); $vu+='n_vpn'; if($vp.Count -and -not $r.web){ $ko+='n_vpn' }
    $r.vu=$vu; $r.ko=$ko; $r.txt=$txt; $r
}
son = {
    $r=@{muet=0;sortie=''}; $vu=@('s_serv'); $ko=@()
    if(@('Audiosrv','AudioEndpointBuilder'|Where-Object{ (Get-Service $_).Status -ne 'Running' }).Count){ $ko+='s_serv' }
    $vu+='s_pil'; if(@(Appareil-Casse @('MEDIA','AudioEndpoint')).Count){ $ko+='s_pil' }
    try{ if([Bouee.Son]::Existe(0)){ $vu+='s_muet','s_sort','s_app'; $r.sortie=[Bouee.Son]::NomDefaut(0); $r.muet=[int]([Bouee.Son]::Muet(0) -or [Bouee.Son]::Volume(0) -lt 4); if([Bouee.Son]::LogicielsCoupes($false)){ $ko+='s_app' } } elseif($ko -notcontains 's_serv' -and $ko -notcontains 's_pil'){ $ko+='s_pil' } }catch{}
    $r.vu=$vu; $r.ko=$ko; $r
}
maj = {
    $vu=@('j_serv','j_red','j_bleu'); $ko=@(); $txt=@{}; $r=@{maj=''}
    if((Get-CimInstance Win32_Service -Filter "Name='wuauserv'").StartMode -eq 'Disabled'){ $ko+='j_serv' }
    if((Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')){ $ko+='j_red' }
    try{ $s=(New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher(); $n=$s.GetTotalHistoryCount(); $h=@(); if($n){ $h=@($s.QueryHistory(0,[math]::Min($n,60))) }; $vu+='maj'
        foreach($x in $h){ if([int]$x.ResultCode -eq 4 -and $x.Date -gt (Get-Date).AddDays(-45)){ $t=$x.Title; if(-not @($h|Where-Object{ $_.Title -eq $t -and [int]$_.ResultCode -eq 2 -and $_.Date -ge $x.Date }).Count){ $r.maj='0x{0:x8}' -f [int]$x.HResult; break } } }
        $d=@($h|Where-Object{ [int]$_.ResultCode -eq 2 -and $_.Date -gt (Get-Date).AddDays(-3) -and $_.Title -notmatch 'Defender|Antivirus|veille de s|Intelligence' })[0]
        $r.hist=@(); if($d){ $r.hist=@(@{g=@('imp','son','net','ecran','maj','blue','mic');t="Une mise à jour de Windows a été installée le $($d.Date.ToLocalTime().ToString('dd/MM')) : $($d.Title)."}) } }catch{}
    $b=@(Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Microsoft-Windows-WER-SystemErrorReporting';Id=1001;StartTime=(Get-Date).AddDays(-14)} -MaxEvents 10 -EA SilentlyContinue)
    if($b.Count){ $ko+='j_bleu'; $c=''; if($b[0].Message -match '0x[0-9a-fA-F]{8}'){ $c=$Matches[0] }; $txt.j_bleu=@{t="L'ordinateur a eu $($b.Count) écran$(if($b.Count -gt 1){'s'}) bleu$(if($b.Count -gt 1){'s'}) en deux semaines";d="Le dernier date du $($b[0].TimeCreated.ToString('dd/MM')). Code : $c."} }
    $r.vu=$vu; $r.ko=$ko; $r.txt=$txt; $r
}
nav = {
    $vu=@(); $ko=@(); $txt=@{}; $r=@{notifs=0;accueil=''}; $pr=@($global:NAVS|ForEach-Object{ Nav-Profils $_ })
    if($pr.Count){ $vu+='navig','p_ext','prot'; $f=Nav-Fautifs; $r.notifs=$f.Count; if($f.Count){ $txt.navig=@{t="Des sites affichent des messages dans le coin de l'écran";d="$($f.Count) site$(if($f.Count -gt 1){'s'}) : $((@($f)|Select-Object -First 5) -join ', ')."} }
        if(-not @($pr|Where-Object{ Test-Path (Join-Path $_.FullName 'Extensions\lcncnhcecgfjoepagjcnpemjpfmimdcn') }).Count){ $ko+='p_ext' } }
    try{ $m=@(Get-MpThreat -EA Stop|Where-Object{ $_.IsActive }); $vu+='menaces'; $r.menaces=$m.Count; if($m.Count){ $txt.menaces=@{t="L'antivirus de Windows a trouvé $($m.Count) menace$(if($m.Count -gt 1){'s'})";d=((@($m)|Select-Object -First 3|ForEach-Object{ $_.ThreatName }) -join ', ')} } }catch{}
    $r.vu=$vu; $r.ko=$ko; $r.txt=$txt; $r
}
word = {
    $vu=@('w_inst'); $ko=@(); $txt=@{}; $c2='HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration'
    $w=Reg-Lire 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\winword.exe' '(default)'
    if(-not $w -and -not (Reg-Lire $c2 'ProductReleaseIds')){ return @{vu=$vu;ko=@('w_inst');office=1} }
    $vu+='office','w_compl','w_norm','w_fich','w_recup'
    $p=@(Bureau-Parti|Where-Object{ [string]$_.Properties[0].Value -match '^(winword|excel)\.exe$' })
    $m=@(Modules-Word); if($p.Count -ge 2){ if($m.Count){ $ko+='w_compl'; $txt.w_compl=@{t='Un module ajouté peut bloquer Word';d="Word ou Excel ont planté $($p.Count) fois. Module$(if($m.Count -gt 1){'s'}) : $((@($m)|ForEach-Object{$_.nom}) -join ', ')."} } elseif(@($p|Where-Object{ [string]$_.Properties[0].Value -match 'winword' }).Count -and (Test-Path "$env:APPDATA\Microsoft\Templates\Normal.dotm") -and -not (Test-Path "$env:APPDATA\Microsoft\Templates\Normal.bouee")){ $ko+='w_norm'; $txt.w_norm=@{t='Word plante souvent';d="$($p.Count) arrêts en deux semaines. Son modèle est la cause la plus fréquente."} } else { $ko+='w_fich'; $txt.w_fich=@{t='Word ou Excel plantent souvent';d="$($p.Count) arrêts en deux semaines."} } }
    $u=@(Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Office\UnsavedFiles" -File -EA SilentlyContinue|Where-Object{ $_.LastWriteTime -gt (Get-Date).AddDays(-14) -and $_.Extension -in '.asd','.xlsb','.docx' }); if($u.Count){ $ko+='w_recup' }
    @{vu=$vu;ko=$ko;txt=$txt;office=1}
}
mail = {
    $vu=@(); $ko=@(); $txt=@{}; $a=''; $o=Outlook-Ouvert
    if($o){ $vu+='outlook','m_ligne'; if($o.Session.Offline){ $ko+='m_ligne' }
        try{ $b=@($o.Session.GetDefaultFolder(4).Items|Where-Object{ $_.CreationTime -lt (Get-Date).AddMinutes(-5) }); $vu+='m_envoi'; if($b.Count){ $ko+='m_envoi'; $txt.m_envoi=@{t="$($b.Count) mail$(if($b.Count -gt 1){'s sont bloqués'}else{' est bloqué'}) dans la boîte d'envoi";d='Il empêche les autres de partir.'} } }catch{} }
    @{vu=$vu;ko=$ko;txt=$txt;outlook=1}
}
app = {
    $vu=@(); $ko=@(); $txt=@{}; $r=@{clavier='fr';souris=1;blue=1;mic=1;cam=1;ecran=1;usb=1;batt=1}
    foreach($x in @(@('clavier','c_pil','Keyboard'),@('souris','so_pil','Mouse'),@('cam','a_pil','Camera'),@('usb','','USB'),@('ecran','e_pil','Display'))){
        $d=@(Appareils @($x[2])); if(-not $d.Count){ continue }; $vu+=$x[0]; if($x[1]){ $vu+=$x[1] }; $c=@(Appareil-Casse @($x[2]))
        if($c.Count){ $e=@{t="Windows signale un défaut : $($c[0].FriendlyName)";d='Son pilote est abîmé ou manquant.'}; if($x[1]){ $ko+=$x[1]; $txt[$x[1]]=$e }else{ $r[$x[0]]=0; $txt[$x[0]]=$e } } }
    if(@(Appareils @('Display')|Where-Object{ $_.FriendlyName -match 'Microsoft Basic|de base Microsoft' }).Count){ $ko+='e_pil'; $txt.e_pil=@{t="Le vrai logiciel de l'écran n'est pas installé";d='Windows utilise un affichage de secours.'} }
    $b=Radio-Etat 'Bluetooth'; if($b){ $vu+='blue','b_pil'; if($b -ne 'On'){ $r.blue=0; $txt.blue=@{t='Le Bluetooth est éteint';d='Un casque ou une souris sans fil ne peut pas se relier.'} } }; if(@(Appareil-Casse @('Bluetooth')).Count){ $ko+='b_pil'; if($vu -notcontains 'b_pil'){ $vu+='b_pil' } }
    $k=@((Reg-Lire 'HKCU:\Keyboard Layout\Preload' '1')); $vu+='c_lang','c_aide'; if("$k" -match '0409$' -and (Get-Culture).TwoLetterISOLanguageName -eq 'fr'){ $ko+='c_lang' }
    if([Bouee.Win]::AideClavier()){ $ko+='c_aide' }
    if(-not (Portable)){ $vu+='c_num'; if(-not [Bouee.Win]::Verrou(0x90)){ $ko+='c_num' } }
    foreach($x in @(@('microphone','a_aut'),@('webcam','cam'))){ $t='SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\'+$x[0]; $non=@("HKLM:\$t","HKCU:\$t","HKCU:\$t\NonPackaged"|Where-Object{ (Reg-Lire $_ 'Value') -eq 'Deny' }).Count; if($x[1] -eq 'a_aut'){ $vu+='a_aut'; if($non){ $ko+='a_aut' } } elseif($vu -contains 'cam' -and $non){ $r.cam=0; $txt.cam=@{t='Windows bloque la caméra';d='Les autres ne vous voient pas pendant les appels.'} } }
    if($vu -contains 'cam'){ $q=@(Get-ChildItem 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\webcam' -Recurse -EA SilentlyContinue|Where-Object{ (Reg-Lire $_.PSPath 'LastUsedTimeStart') -and (Reg-Lire $_.PSPath 'LastUsedTimeStop') -eq 0 })[0]; $vu+='a_cam'; if($q){ $ko+='a_cam'; $txt.a_cam=@{t='Un logiciel se sert de la caméra en ce moment';d=(($q.PSChildName -split '#')[-1] -replace '_.*$','')} } }
    $vu+='e_loupe','e_cont'; if(Get-Process Magnify -EA SilentlyContinue){ $ko+='e_loupe' }
    if([Bouee.Win]::ContrasteActif() -or (Reg-Lire 'HKCU:\Software\Microsoft\ColorFiltering' 'Active') -eq 1){ $ko+='e_cont' }
    $n=Ecran-Natif; if($n){ $vu+='e_taille'; $a=[Bouee.Win]::Ecran(); if([math]::Max($a[0],$a[1]) -lt 0.95*[math]::Max($n[0],$n[1])){ $ko+='e_taille'; $txt.e_taille=@{t="L'affichage n'est pas à la bonne taille";d="Il est réglé sur $($a[0]) × $($a[1]). Votre écran est fait pour $($n[0]) × $($n[1])."} } }
    $bt=@(Get-CimInstance Win32_Battery -EA SilentlyContinue)[0]; if($bt -and $bt.BatteryStatus -in 2,3,6,7,8,9){ $vu+='batt' }
    $r.vu=$vu; $r.ko=$ko; $r.txt=$txt; $r
}
# nom exact des appareils, pour les pilotes
pil = {
    $c=Get-CimInstance Win32_ComputerSystem; $l=@{}
    foreach($g in 'souris','clav','ecran','son','net','mic','blue'){ $d=@(Appareils @($global:CLASSES[$g][0])|Where-Object{ $_.InstanceId -notmatch '^(ROOT|SWD)\\' -and ($g -ne 'net' -or $_.FriendlyName -match 'Wi-?Fi|Wireless|802\.11|WLAN') -and ($g -ne 'blue' -or $_.InstanceId -match '^(USB|PCI)') })[0]; if($d){ $l[$g]=[string]$d.FriendlyName } }
    $i=Imp-Choisie $null; @{l=$l;pc="$($c.Manufacturer) $($c.Model)";imp=$(if($i){@{n=$i.n;m=(Imp-Marque "$($i.n) $($i.pil)")}})}
}
}
function Demarrages {
    $l=@(); foreach($h in 'HKCU:','HKLM:'){ foreach($s in @(@('SOFTWARE\Microsoft\Windows\CurrentVersion\Run','Run'),@('SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run','Run32'))){ $k=Get-Item "$h\$($s[0])" -EA SilentlyContinue; if($k){ $ap="$h\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\$($s[1])"; foreach($n in $k.GetValueNames()){ if($n){ $e=Reg-Lire $ap $n; $l+=@{n=$n;c=[string]$k.GetValue($n);ap=$ap;actif=-not ($e -is [byte[]] -and ($e[0] -band 1))} } } } } }; $l
}
function Modules-Word { foreach($h in 'HKCU:\Software','HKLM:\SOFTWARE'){ foreach($k in @(Get-ChildItem "$h\Microsoft\Office\Word\Addins" -EA SilentlyContinue)){ if((Reg-Lire $k.PSPath 'LoadBehavior') -eq 3){ $n=[string](Reg-Lire $k.PSPath 'FriendlyName'); if(-not $n){ $n=$k.PSChildName }; if("$n $($k.PSChildName)" -notmatch 'Microsoft|OneNote|Teams|Skype'){ @{nom=$n;p=$k.PSPath} } } } } }
function Outlook-Ouvert { if(Get-Process OUTLOOK -EA SilentlyContinue){ try{ [Runtime.InteropServices.Marshal]::GetActiveObject('Outlook.Application') }catch{ $null } } }
# Taille conseillée, lue dans la fiche de l'écran lui-même (un seul écran branché)
function Ecran-Natif { $m=@(Appareils @('Monitor')); if($m.Count -ne 1){ return $null }; $e=Reg-Lire "HKLM:\SYSTEM\CurrentControlSet\Enum\$($m[0].InstanceId)\Device Parameters" 'EDID'; if($e -isnot [byte[]] -or $e.Length -lt 72 -or ($e[54] -eq 0 -and $e[55] -eq 0)){ return $null }; $l=$e[56]+(($e[58] -band 0xF0)*16); $h=$e[59]+(($e[61] -band 0xF0)*16); if($l -ge 1024 -and $h -ge 600){ ,@($l,$h) } }
