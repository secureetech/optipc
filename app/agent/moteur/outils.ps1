# ===== Agent virtuel SecureeTech : outils communs. PowerShell 5.1, exécuté dans le logiciel.
$global:DOS = Join-Path $env:LOCALAPPDATA 'AgentVirtuel'
function Rep($ok,[string]$dit=''){ @{ok=[bool]$ok;dit=$dit} }
function Reg-Lire($p,$n){ try{ (Get-ItemProperty -LiteralPath $p -Name $n -EA Stop).$n }catch{ $null } }
# Valeur en octets : la virgule garde le tableau d'octets entier, sinon PowerShell le défait.
function Reg-Octets($p,$n){ $v=$null; try{ $v=(Get-ItemProperty -LiteralPath $p -Name $n -EA Stop).$n }catch{}; if($v -is [byte[]]){ ,$v } }
# Écrit une valeur et garde l'ancienne, pour pouvoir remettre comme avant.
function Reg-Mettre($p,$n,$v,$type='DWord'){
    $av = Reg-Lire $p $n
    if(-not (Test-Path -LiteralPath $p)){ New-Item -Path $p -Force | Out-Null }
    New-ItemProperty -LiteralPath $p -Name $n -Value $v -PropertyType $type -Force | Out-Null
    if($null -ne $global:AVANT){ [void]$global:AVANT.Add(@{p=$p;n=$n;v=$av;t=$type}) }
}
function Reg-Oter($p,$n){ $av = Reg-Lire $p $n; if($null -ne $av){ Remove-ItemProperty -LiteralPath $p -Name $n -Force -EA SilentlyContinue; if($null -ne $global:AVANT){ [void]$global:AVANT.Add(@{p=$p;n=$n;v=$av;t='String'}) } } }
function Portable { [bool](Get-CimInstance Win32_Battery -EA SilentlyContinue) }
# Lance un programme de Windows sans fenêtre et attend sa fin.
function Executer([string]$exe,[string]$arguments='',[int]$sec=60){
    $i = New-Object Diagnostics.ProcessStartInfo $exe,$arguments
    $i.UseShellExecute=$false; $i.CreateNoWindow=$true; $i.RedirectStandardOutput=$true; $i.RedirectStandardError=$true
    $p = [Diagnostics.Process]::Start($i); $s=$p.StandardOutput.ReadToEndAsync(); $e=$p.StandardError.ReadToEndAsync()
    if(-not $p.WaitForExit($sec*1000)){ try{$p.Kill()}catch{}; return @{code=-1;txt=''} }
    @{code=$p.ExitCode;txt=($s.Result+$e.Result)}
}
function Tcp([string]$h,[int]$port,[int]$ms=1500){
    $c = New-Object Net.Sockets.TcpClient
    try{ $a=$c.BeginConnect($h,$port,$null,$null); if($a.AsyncWaitHandle.WaitOne($ms)){ $c.EndConnect($a); $c.Connected } else { $false } }catch{ $false }finally{ $c.Close() }
}
function Web-Repond {
    foreach($u in 'http://www.msftconnecttest.com/connecttest.txt','http://detectportal.firefox.com/success.txt'){
        try{ $q=[Net.WebRequest]::Create($u); $q.Timeout=5000; $q.Proxy=[Net.WebRequest]::DefaultWebProxy; $r=$q.GetResponse(); $t=(New-Object IO.StreamReader $r.GetResponseStream()).ReadToEnd(); $r.Close(); if($t -match 'Microsoft Connect Test|success'){ return $true } }catch{}
    }
    $false
}
# Démarre un service, et le remet en marche automatique s'il avait été désactivé.
function Service-Relancer([string]$n,[string]$mode='Automatic'){
    $s = Get-Service $n -EA Stop
    if((Get-CimInstance Win32_Service -Filter "Name='$n'").StartMode -eq 'Disabled'){ Set-Service $n -StartupType $mode }
    if($s.Status -eq 'Running'){ Restart-Service $n -Force -EA SilentlyContinue } else { Start-Service $n }
    (Get-Service $n).WaitForStatus('Running','00:00:20')
    (Get-Service $n).Status -eq 'Running'
}
# ── appareils ──
function Appareils($classes){ @(Get-PnpDevice -PresentOnly -EA SilentlyContinue | Where-Object { $classes -contains $_.Class }) }
function Appareil-Casse($classes){ @(Appareils $classes | Where-Object { $_.Status -eq 'Error' -and $_.Problem -notin 22,'CM_PROB_DISABLED' }) }
function Appareil-Neuf($d){
    # Retire l'appareil de Windows puis relance la détection : Windows remet le pilote qu'il a déjà.
    $r = Executer 'pnputil.exe' ('/remove-device "' + $d.InstanceId + '"') 60
    [void](Executer 'pnputil.exe' '/scan-devices' 60); Start-Sleep 4
    $n = Get-PnpDevice -InstanceId $d.InstanceId -EA SilentlyContinue
    if($r.code -ne 0 -and (-not $n -or $n.Status -ne 'OK')){ Disable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -EA SilentlyContinue; Start-Sleep 2; Enable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -EA SilentlyContinue; Start-Sleep 2; $n = Get-PnpDevice -InstanceId $d.InstanceId -EA SilentlyContinue }
    $n -and $n.Status -eq 'OK'
}
# ── Wi-Fi et Bluetooth : interrupteurs de Windows ──
function Attendre-WinRT($op,$type){
    $m = [WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
    $t = $m.MakeGenericMethod($type).Invoke($null,@($op)); if($t.Wait(10000)){ $t.Result }
}
function Radios {
    try{
        Add-Type -AssemblyName System.Runtime.WindowsRuntime
        [void][Windows.Devices.Radios.Radio,Windows.System.Devices,ContentType=WindowsRuntime]
        [void][Windows.Devices.Radios.RadioState,Windows.System.Devices,ContentType=WindowsRuntime]
        [void][Windows.Devices.Radios.RadioAccessStatus,Windows.System.Devices,ContentType=WindowsRuntime]
        [void](Attendre-WinRT ([Windows.Devices.Radios.Radio]::RequestAccessAsync()) ([Windows.Devices.Radios.RadioAccessStatus]))
        @(Attendre-WinRT ([Windows.Devices.Radios.Radio]::GetRadiosAsync()) ([System.Collections.Generic.IReadOnlyList[Windows.Devices.Radios.Radio]]))|ForEach-Object{ $_ }
    }catch{ @() }
}
function Radio-Etat([string]$sorte){ $r=@(Radios|Where-Object{ [string]$_.Kind -eq $sorte })[0]; if($r){ [string]$r.State } }
function Radio-Mettre([string]$sorte,[string]$etat){ $r=@(Radios|Where-Object{ [string]$_.Kind -eq $sorte })[0]; if(-not $r){ return $false }; [string](Attendre-WinRT ($r.SetStateAsync($etat)) ([Windows.Devices.Radios.RadioAccessStatus])) -eq 'Allowed' }
# ── imprimantes ──
$global:FAUSSES = 'PDF|XPS|OneNote|\bFax\b|PORTPROMPT|^nul:|AnyDesk|Send To|Envoyer|TeamViewer|RustDesk|MeshCentral|Journal|Redirect'
# Lues dans le registre : fonctionne même quand le service d'impression est arrêté.
function Imprimantes {
    $def = ([string](Reg-Lire 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows' 'Device') -split ',')[0]
    $l = @(); foreach($k in @(Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Print\Printers' -EA SilentlyContinue)){
        $p = Get-ItemProperty -LiteralPath $k.PSPath -EA SilentlyContinue; if(-not $p.Name){ continue }
        $l += @{n=[string]$p.Name;port=[string]$p.Port;pil=[string]$p.'Printer Driver';def=($p.Name -eq $def);vrai=-not ("$($p.Name) $($p.Port) $($p.'Printer Driver')" -match $global:FAUSSES -or [string]$p.Port -match '^TS\d{3}$')} }
    foreach($k in @(Get-ChildItem 'HKCU:\Printers\Connections' -EA SilentlyContinue)){ $n = $k.PSChildName -replace ',','\'; $l += @{n=$n;port=$n;pil='';def=($n -eq $def);vrai=$true;partage=$true} }
    ,$l
}
function Imp-Adresse($i){
    if($i.partage){ return '' }
    $h = Reg-Lire "HKLM:\SYSTEM\CurrentControlSet\Control\Print\Monitors\Standard TCP/IP Port\Ports\$($i.port)" 'HostName'
    if(-not $h){ $h = Reg-Lire "HKLM:\SYSTEM\CurrentControlSet\Control\Print\Monitors\Standard TCP/IP Port\Ports\$($i.port)" 'IPAddress' }
    if(-not $h -and $i.port -match '(\d{1,3}(\.\d{1,3}){3})'){ $h = $Matches[1] }
    # port WSD : l'adresse est écrite dans la fiche de l'appareil
    if(-not $h -and $i.port -like 'WSD*'){ $u=[string](Reg-Lire "HKLM:\SYSTEM\CurrentControlSet\Control\Print\Monitors\WSD Port\Ports\$($i.port)" 'Printer UUID'); if($u -match '[0-9a-fA-F-]{36}'){ $u=$Matches[0]; foreach($k in @(Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Enum\SWD\DAFWSDProvider' -EA SilentlyContinue|Where-Object{ $_.PSChildName -like "*$u*" })){ if([string](Reg-Lire $k.PSPath 'LocationInformation') -match '(\d{1,3}(\.\d{1,3}){3})'){ $h=$Matches[1] } } } }
    [string]$h
}
function Imp-Marque([string]$t){ foreach($m in 'canon','epson','brother','samsung','lexmark','xerox','hp'){ if($t -match $m){ return $m } }; if($t -match 'deskjet|laserjet|officejet|envy|hewlett'){ return 'hp' }; if($t -match 'pixma'){ return 'canon' }; '' }
# Répond ? 1 oui, 0 non, -1 on ne sait pas
function Imp-Repond($i){
    $h = Imp-Adresse $i
    if($h){ foreach($p in 9100,631,80){ if(Tcp $h $p 1200){ return 1 } }; return 0 }
    if($i.port -match '^USB\d'){
        $d = @(Get-PnpDevice -PresentOnly -EA SilentlyContinue | Where-Object { $_.InstanceId -like 'USBPRINT\*' })
        return [int]($d.Count -gt 0)
    }
    try{ $w = Get-CimInstance Win32_Printer -Filter ("Name='" + ($i.n -replace '\\','\\' -replace "'","\'") + "'") -EA Stop; if($w.DetectedErrorState -eq 9 -or $w.WorkOffline){ return 0 } }catch{}
    -1
}
# Demande son modèle à une imprimante du réseau (SNMP, lecture seule)
function Imp-Modele([string]$ip){
    $u = New-Object Net.Sockets.UdpClient
    try{
        $u.Client.ReceiveTimeout = 900
        [byte[]]$oid = 0x2B,6,1,2,1,0x19,3,2,1,3,1
        [byte[]]$var = @(0x30,($oid.Length+4),6,$oid.Length)+$oid+@(5,0)
        [byte[]]$corps = @(2,1,1,2,1,0,2,1,0,0x30,$var.Length)+$var
        [byte[]]$pdu = @(0xA0,$corps.Length)+$corps
        [byte[]]$com = [Text.Encoding]::ASCII.GetBytes('public')
        [byte[]]$msg = @(2,1,0,4,$com.Length)+$com+$pdu
        [byte[]]$tout = @(0x30,$msg.Length)+$msg
        [void]$u.Send($tout,$tout.Length,$ip,161)
        $ep = New-Object Net.IPEndPoint ([Net.IPAddress]::Any),0
        $r = $u.Receive([ref]$ep); $t = [Text.Encoding]::ASCII.GetString($r); $o = $t.IndexOf([Text.Encoding]::ASCII.GetString($oid),[StringComparison]::Ordinal)
        if($o -gt 0){ ($t.Substring($o+$oid.Length+2) -replace '[^\x20-\x7E]','').Trim() } else { '' }
    }catch{ '' }finally{ $u.Close() }
}
# Sans Get-NetIPConfiguration : il échoue quand il y a plusieurs cartes réseau (Hyper-V, VPN…). La carte qui a une box, le Wi-Fi ou le câble d'abord.
function Reseau-Ici {
    $l=@([Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()|Where-Object{ [string]$_.OperationalStatus -eq 'Up' -and [string]$_.NetworkInterfaceType -notin 'Loopback','Tunnel','Ppp' }|ForEach-Object{ $p=$_.GetIPProperties(); $g=@($p.GatewayAddresses|Where-Object{ [string]$_.Address.AddressFamily -eq 'InterNetwork' -and [string]$_.Address -ne '0.0.0.0' })[0]; $a=@($p.UnicastAddresses|Where-Object{ [string]$_.Address.AddressFamily -eq 'InterNetwork' })[0]; if($g -and $a){ @{ip=[string]$a.Address;box=[string]$g.Address;carte=$_.Name;v=[int]("$($_.Description)" -match 'virtual|hyper-v|vmware|TAP|WireGuard|VPN')} } }|Sort-Object { $_.v })
    if($l.Count){ $l[0] }
}
# Cherche les imprimantes allumées sur le réseau de la maison
function Imp-Chercher {
    $r = Reseau-Ici; if(-not $r -or -not $r.ip){ return ,@() }
    # la box, l'ordinateur et ce qui n'est pas une imprimante sont écartés : sans modèle, on ne garde pas
    ,@([AgentVirtuel.Imprimante]::Chercher($r.ip.Substring(0,$r.ip.LastIndexOf('.')+1),1900) | Where-Object { $_ -ne $r.box -and ($_ -ne $r.ip -or ([AgentVirtuel.Win]::Essai -and $env:AGENT_IMP)) } | ForEach-Object { $m=''; $e=[AgentVirtuel.Imprimante]::Etat($_); if($e){ $m=[string]$e.modele }; if(-not $m){ $m=Imp-Modele $_ }; @{ip=$_;m=$m} } | Where-Object { $_.m })
}
# Même modèle : le numéro (2710, TS3350…) doit être dans les deux noms
function Meme-Modele([string]$a,[string]$b){ $x=[regex]::Matches($a.ToUpper(),'[A-Z]*-?\d{3,5}[A-Z]*')|ForEach-Object{$_.Value -replace '\D',''}; foreach($n in $x){ if($n -and $b -match "(?<!\d)$n(?!\d)"){ return $true } }; $false }
# L'imprimante dont on parle : la principale si c'est une vraie, sinon celle qui répond
function Imp-Choisie($nom){
    $v = @((Imprimantes) | Where-Object { $_.vrai }); if(-not $v.Count){ return $null }
    if($nom){ $x = @($v | Where-Object { $_.n -eq $nom })[0]; if($x){ return $x } }
    $x = @($v | Where-Object { $_.def })[0]; if($x){ return $x }
    if($v.Count -gt 1){ foreach($i in $v){ if((Imp-Repond $i) -eq 1){ return $i } } }
    $v[0]
}
function Imp-Cim($nom){ Get-CimInstance Win32_Printer -EA Stop | Where-Object { $_.Name -eq $nom } | Select-Object -First 1 }
function Page-Test($nom){ $w = Imp-Cim $nom; if(-not $w){ return $false }; (Invoke-CimMethod -InputObject $w -MethodName PrintTestPage).ReturnValue -eq 0 }
# ── navigateurs ──
$global:NAVS = @(@{n='Chrome';exe='chrome';d="$env:LOCALAPPDATA\Google\Chrome\User Data"},@{n='Edge';exe='msedge';d="$env:LOCALAPPDATA\Microsoft\Edge\User Data"},@{n='Brave';exe='brave';d="$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data"})
$global:NOTIFOK = 'google\.|gmail|youtube|facebook|messenger|whatsapp|outlook|live\.com|office|microsoft|teams|orange\.fr|free\.fr|sfr\.fr|laposte|yahoo|slack|zoom|leboncoin|secureetech|gouv\.fr|ameli|doctolib'
function Nav-Profils($nv){ if(Test-Path $nv.d){ @(Get-ChildItem $nv.d -Directory -EA SilentlyContinue | Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' }) } else { @() } }
function Nav-Lire($f){ $s = New-Object Web.Script.Serialization.JavaScriptSerializer; $s.MaxJsonLength=[int]::MaxValue; $s.RecursionLimit=500; $s.DeserializeObject([IO.File]::ReadAllText($f)) }
function Nav-Notifs($pref){ $o=$pref; foreach($k in 'profile','content_settings','exceptions','notifications'){ if($o -and $o.ContainsKey($k)){ $o=$o[$k] } else { return $null } }; $o }
function Nav-Fautifs {
    $l=@(); foreach($nv in $global:NAVS){ foreach($pr in (Nav-Profils $nv)){ try{ $n = Nav-Notifs (Nav-Lire (Join-Path $pr.FullName 'Preferences')); if($n){ foreach($k in @($n.Keys)){ if([int]$n[$k]['setting'] -eq 1 -and $k -notmatch $global:NOTIFOK){ $l += (($k -split ',')[0] -replace '^https?://|:\d+$','') } } } }catch{} } }
    ,@($l | Select-Object -Unique)
}
function Bureau-Parti { @(Get-WinEvent -FilterHashtable @{LogName='Application';ProviderName='Application Error';Id=1000;StartTime=(Get-Date).AddDays(-14)} -MaxEvents 300 -EA SilentlyContinue) }
# ── point d'entrée : Lire un domaine, ou Faire une réparation connue ──
function Appel-Agent([string]$quoi,[string]$id,[string]$p){
    $o = $null; if($p){ try{ $o = $p | ConvertFrom-Json }catch{} }
    if($quoi -eq 'lire'){ if($global:LIRE.ContainsKey($id)){ return & $global:LIRE[$id] $o } ; return @{vu=@();ko=@()} }
    if($quoi -eq 'liste'){ return @{rep=@($global:REP.Keys);act=@($global:ACT.Keys);reg=@($global:REGL.Keys);ord=@($global:ORD.Keys);suite=@('SecureeTech PDF','SecureeTech Recovery','OptiPC'|Where-Object{ $n=$_; @($env:ProgramData,$env:APPDATA|ForEach-Object{ Get-ChildItem "$_\Microsoft\Windows\Start Menu\Programs" -Recurse -Filter "$n*.lnk" -EA SilentlyContinue }).Count })} }
    if($quoi -eq 'avant'){ return Remettre-Avant }
    if($quoi -eq 'licence'){ if($id -eq 'activer'){ return Licence-Activer ([string]$o.cle) }; if($id -eq 'prix'){ return Prix-Agent }; if($id -eq 'offerte'){ return Offre-Prendre }; if($id -eq 'finie'){ return Offre-Finir }; return Licence-Renouveler }
    if($quoi -eq 'maj'){ return Maj-Agent }
    if($quoi -eq 'bug'){ return Envoyer '/v1/bug' $o }
    if($quoi -eq 'remontees'){ return Envoyer '/v1/agent/remontees' $o }
    if($quoi -in 'rep','act' -and $id -notin $global:LIBRES -and -not (Licence-Etat).pro -and -not (Offre-EnCours)){ return @{ok=$false;premium=$true} }
    $t = @{rep=$global:REP;act=$global:ACT;reg=$global:REGL;ord=$global:ORD}[$quoi]
    if(-not $t -or -not $t.ContainsKey($id)){ return Rep $false "Je ne sais pas encore faire cela tout seul." }
    $e = $t[$id]
    # e.u : partie faite avec le compte du client ; e.a : partie qui demande l'accord de Windows
    if($global:ADM){ if($e.a){ return @(& $e.a $o)[-1] } ; return Rep $true }
    $global:AVANT = New-Object Collections.ArrayList
    $r = $null; if($e.u){ $r = @(& $e.u $o)[-1] }
    if($quoi -eq 'reg'){ try{ [IO.Directory]::CreateDirectory($global:DOS)|Out-Null; [IO.File]::WriteAllText("$($global:DOS)\avant.json",(ConvertTo-Json @{l=@($global:AVANT)} -Depth 5)) }catch{}; if($r -is [hashtable]){ $r.avant = $global:AVANT.Count } }
    $global:AVANT = $null
    if($e.a -and -not ($r -is [hashtable] -and $r.ContainsKey('ok') -and (-not $r.ok -or $r.fini))){ return @{ok=$true;adm=$true;noms=@($r.noms)} }
    $r
}
function Remettre-Avant {
    $f = "$($global:DOS)\avant.json"; if(-not (Test-Path $f)){ return Rep $false "Il n'y a rien à remettre." }
    foreach($x in @((Get-Content $f -Raw | ConvertFrom-Json).l)){ if($null -eq $x.v){ Remove-ItemProperty -LiteralPath $x.p -Name $x.n -Force -EA SilentlyContinue } else { New-ItemProperty -LiteralPath $x.p -Name $x.n -Value $x.v -PropertyType $x.t -Force | Out-Null } }
    Remove-Item $f -Force; [AgentVirtuel.Win]::Prevenir('ImmersiveColorSet'); Rep $true "C'est remis comme avant."
}
