# ===== Ordinateur lent : santé du disque, démarrage, effets visuels, services. Tout ce qui est coupé peut être remis.
# ── santé du disque ──
# L'avis, à part, pour pouvoir l'essayer avec de faux disques. niv : ok, voir (à surveiller), changer.
function Disque-Avis($e){
    $c=@(); $v=@()
    if($e.sante -eq 'Unhealthy'){ $c+='Windows le déclare en panne' }
    if($e.annonce){ $c+='il annonce lui-même une panne proche' }
    if($null -ne $e.usure -and $e.usure -ge 95){ $c+="il est usé à $($e.usure) %" } elseif($null -ne $e.usure -and $e.usure -ge 80){ $v+="il est usé à $($e.usure) %" }
    if($e.perdus -gt 0 -and $e.abimes -gt 0){ $c+="des morceaux sont devenus illisibles" } elseif($e.perdus -gt 0){ $v+='il a déjà mal lu des données' } elseif($e.abimes -ge 20){ $c+="Windows a noté $($e.abimes) zones abîmées en un mois" } elseif($e.abimes -gt 0){ $v+="Windows a noté $($e.abimes) zone$(if($e.abimes -gt 1){'s'}) abîmée$(if($e.abimes -gt 1){'s'}) en un mois" }
    if($e.sante -eq 'Warning'){ $v+='Windows signale un problème' }
    if($c.Count){ @{niv='changer';pourquoi=($c -join ', ')} } elseif($v.Count){ @{niv='voir';pourquoi=($v -join ', ')} } else { @{niv='ok';pourquoi=''} }
}
# Les disques à l'intérieur de l'ordinateur. $fond : lit aussi ce que le disque dit de lui-même (demande l'accord de Windows).
function Disques-Etat([bool]$fond){
    $w=''; try{ $w=[string](Get-Partition -DriveLetter ($env:SystemDrive)[0] -EA Stop).DiskNumber }catch{}
    $n7=@{}; $n52=@{}; foreach($x in @(Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='disk';Id=7,52;StartTime=(Get-Date).AddDays(-30)} -MaxEvents 300 -EA SilentlyContinue)){ if([string]@($x.Properties)[0].Value -match 'Harddisk(\d+)'){ $k=$Matches[1]; if($x.Id -eq 52){ $n52[$k]=1 } else { $n7[$k]=1+[int]$n7[$k] } } }
    $sm=@{}; if($fond){ try{ $l=@(Get-CimInstance Win32_DiskDrive -EA Stop); foreach($p in @(Get-CimInstance -Namespace root\wmi -ClassName MSStorageDriver_FailurePredictStatus -OperationTimeoutSec 8 -EA Stop|Where-Object{ $_.PredictFailure })){ foreach($d in $l){ if($p.InstanceName -like "$($d.PNPDeviceID.Replace('[','``['))*"){ $sm[[string]$d.Index]=1 } } } }catch{} }
    foreach($d in @(Get-PhysicalDisk -EA Stop|Where-Object{ [string]$_.BusType -notin 'USB','1394','File Backed Virtual' })){
        $k=[string]$d.DeviceId; $h=[int64]0; $e=@{sante=[string]$d.HealthStatus;annonce=[bool]($n52[$k] -or $sm[$k] -or ([string]$d.OperationalStatus -match 'Predictive'));usure=$null;perdus=0;abimes=[int]$n7[$k]}
        if($fond){ try{ $r=$d|Get-StorageReliabilityCounter -EA Stop; if($r){ if($null -ne $r.Wear -and $r.Wear -gt 0 -and $r.Wear -le 255 -and [string]$d.MediaType -ne 'HDD'){ $e.usure=[int]$r.Wear }; if($r.ReadErrorsUncorrected){ $e.perdus=[int64]$r.ReadErrorsUncorrected }; if($r.PowerOnHours){ $h=[int64]$r.PowerOnHours } } }catch{} }
        $a=Disque-Avis $e
        @{nom=([string]$d.FriendlyName).Trim();win=[int]($k -eq $w);type=$(if([string]$d.BusType -match 'NVMe'){'SSD'}elseif([string]$d.BusType -match '^SD$|MMC'){'eMMC'}elseif([string]$d.MediaType -in 'SSD','HDD'){[string]$d.MediaType}else{''});taille=[int]($d.Size/1e9);heures=$h;usure=$e.usure;niv=$a.niv;pourquoi=$a.pourquoi}
    }
}
function Disque-Pire($l){ foreach($n in 'changer','voir'){ $x=@($l|Where-Object{ $_.niv -eq $n })[0]; if($x){ return $x } } }
function Disque-Controler {
    $l=@(Disques-Etat $true); if(-not $l.Count){ return Rep $false "Windows ne donne pas d'informations sur le disque." }
    $p=Disque-Pire $l; $r=Rep $true $(if(-not $p){'Le disque est en bon état'}elseif($p.niv -eq 'changer'){"Le disque est à changer : $($p.pourquoi). Copiez vos photos et vos papiers dès aujourd'hui sur un autre disque."}else{"Le disque est à surveiller : $($p.pourquoi). Faites une copie de vos fichiers importants."})
    $r.disques=$l; $r.niv=$(if($p){$p.niv}else{'ok'}); if($r.niv -eq 'changer'){ $r.stop=$true }; $r
}

# ── ce qui a été coupé, gardé dans le registre : la partie de Windows (HKLM) n'est modifiable qu'avec son accord ──
function Garde-Cle([string]$quoi,[bool]$admin){ $k="$(if($admin){'HKLM:'}else{'HKCU:'})\SOFTWARE\SecureeTech\AgentVirtuel\Avant\$quoi"; if(-not (Test-Path $k)){ New-Item $k -Force|Out-Null }; $k }
function Garde-Mettre([string]$quoi,[bool]$admin,[string]$nom,[string]$val){ $k=Garde-Cle $quoi $admin; if($null -eq (Reg-Lire $k $nom)){ New-ItemProperty -LiteralPath $k -Name $nom -Value $val -PropertyType String -Force|Out-Null } }
function Garde-Liste([string]$quoi,[bool]$admin){ $k=Get-Item (Garde-Cle $quoi $admin); foreach($n in $k.GetValueNames()){ @{n=$n;v=[string]$k.GetValue($n)} } }
function Garde-Oter([string]$quoi,[bool]$admin){ Remove-Item (Garde-Cle $quoi $admin) -Recurse -Force -EA SilentlyContinue }

# ── démarrage ──
# On coupe tout, sauf ce qui protège, fait marcher un appareil, sauvegarde ou aide à lire l'écran. Un nom reconnu dans INUTILES est toujours coupé.
$global:GARDER='secur|defend|avast|\bavg|avira|kaspersky|norton|symantec|mcafee|bitdefender|\beset\b|egui|malwarebytes|mbam|trend ?micro|f-secure|\bpanda|sophos|g ?data|webroot|vigilance|adwcleaner|realtek|\brtk|rtkaud|ravcpl|ravbg|waves|maxx|dolby|\bdts|nahimic|conexant|smartaudio|sonic|audio|\bidt|synaptics|syntp|\betd|\belan|\balps|apoint|touch|logi|setpoint|intellipoint|itype|wacom|mouse|souris|keyboard|clavier|\bhp\b|\\hp\\|hewlett|canon|epson|brother|lexmark|xerox|ricoh|kyocera|print|imprim|scan|onedrive|dropbox|googledrive|google\\drive|icloud|apple\\internet|pcloud|nextcloud|owncloud|kdrive|\bmega|hubic|backup|sauvegarde|acronis|veeam|easeus|macrium|igfx|\bintel|nvidia|\bamd\b|radeon|\\ati |lenovo|asus|\bdell|\bacer|toshiba|dynabook|vaio|\bmsi\\|fujitsu|hotkey|bluetooth|fingerprint|goodix|validity|optipc|secureetech|agentvirtuel|mesh ?agent|anydesk|teamviewer|getscreen|rustdesk|supremo|dashlane|1password|bitwarden|keepass|lastpass|vpn|wireguard|nvda|jaws|zoomtext|supernova|dragon|magnif|loupe|narrator|ctfmon|battery|batterie|thermal|fan ?control|yubi|carte ?vitale|cps'
function Demarrage-Nom([string]$n,[string]$c){ $e=if($c -match '([^\\"/]+)\.exe'){$Matches[1]}else{$n}; $x=($n -replace '\.lnk$|_[0-9A-F]{16,}$|\s*\(.*\)$','').Trim(); if($x -match '^com\.squirrel\.'){ $x=($x -split '\.')[2] } elseif($x.Length -gt 30 -or $x -match '^\{'){ $x=$e }; if($x -match '^GoogleChromeAutoLaunch'){'Chrome'}elseif($x -match '^MicrosoftEdgeAutoLaunch'){'Edge'}else{$x} }
function Demarrage-Inutile($x){ if($x.n -match $global:INUTILES){ return $true }; if($x.c -match '(?i)^"?(%windir%|%systemroot%|[a-z]:\\windows)\\' -or -not $x.c){ return $false }; "$($x.n) $($x.c)" -notmatch $global:GARDER }
function Demarrage-Couper([bool]$admin){
    foreach($x in @(Demarrages|Where-Object{ $_.actif -and ($_.ap -like 'HKLM:*') -eq $admin })){ if(-not (Demarrage-Inutile $x)){ continue }
        try{ $av=Reg-Octets $x.ap $x.n; if(-not(Test-Path $x.ap)){ New-Item $x.ap -Force|Out-Null }
            New-ItemProperty -LiteralPath $x.ap -Name $x.n -Value ([byte[]](3,0,0,0,0,0,0,0,0,0,0,0)) -PropertyType Binary -Force|Out-Null
            Garde-Mettre 'Demarrage' $admin "$(($x.ap -split '\\')[-1])|$($x.n)" $(if($av -is [byte[]]){[Convert]::ToBase64String($av)}else{''}); Demarrage-Nom $x.n $x.c }catch{} }
}
function Demarrage-Remettre([bool]$admin){
    $b="$(if($admin){'HKLM:'}else{'HKCU:'})\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved"
    foreach($g in @(Garde-Liste 'Demarrage' $admin)){ $d,$n=$g.n -split '\|',2; if($d -notin 'Run','Run32','StartupFolder'){ continue }
        try{ if($g.v){ New-ItemProperty -LiteralPath "$b\$d" -Name $n -Value ([Convert]::FromBase64String($g.v)) -PropertyType Binary -Force|Out-Null } else { Remove-ItemProperty -LiteralPath "$b\$d" -Name $n -Force -EA Stop } }catch{} }
    Garde-Oter 'Demarrage' $admin
}

# ── effets visuels : animations et transparence. Le lissage des lettres reste allumé. ──
$global:EFFETS=@(@('HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize','EnableTransparency'),@('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced','TaskbarAnimations'))
function Effets-Baisser {
    foreach($e in $global:EFFETS){ $av=Reg-Lire $e[0] $e[1]; Garde-Mettre 'Effets' $false $e[1] $(if($null -eq $av){'-'}else{"$av"}); Reg-Mettre $e[0] $e[1] 0 }
    Garde-Mettre 'Effets' $false 'Animations' ([AgentVirtuel.Win]::LireEffets()); [AgentVirtuel.Win]::MettreEffets('0000000'); [AgentVirtuel.Win]::Prevenir('ImmersiveColorSet')
    Rep ([AgentVirtuel.Win]::LireEffets() -notmatch '1') 'Animations et transparence coupées'
}
function Effets-Remettre {
    foreach($g in @(Garde-Liste 'Effets' $false)){ if($g.n -eq 'Animations'){ if($g.v -match '^[01]{7}$'){ [AgentVirtuel.Win]::MettreEffets($g.v) }; continue }; $e=@($global:EFFETS|Where-Object{ $_[1] -eq $g.n })[0]; if(-not $e){ continue }; if($g.v -eq '-'){ Remove-ItemProperty -LiteralPath $e[0] -Name $e[1] -Force -EA SilentlyContinue } else { Reg-Mettre $e[0] $e[1] ([int]$g.v) } }
    [AgentVirtuel.Win]::Prevenir('ImmersiveColorSet'); Garde-Oter 'Effets' $false
}

# ── services inutiles chez un particulier. Ni la recherche, ni SysMain, ni l'impression, ni les mises à jour. ──
$global:SERVICES=[ordered]@{DiagTrack='envoi de données à Microsoft';dmwappushservice='envoi de données à Microsoft';XblAuthManager='Xbox';XblGameSave='Xbox';XboxNetApiSvc='Xbox';Fax='fax';MapsBroker='cartes hors connexion';RetailDemo='mode démo magasin';RemoteRegistry='accès à distance au registre'}
function Services-Couper {
    $jeux=[bool](Get-Service GamingServices -EA SilentlyContinue); $d=@()
    foreach($n in $global:SERVICES.Keys){ $s=Get-CimInstance Win32_Service -Filter "Name='$n'" -EA SilentlyContinue; if(-not $s -or $s.StartMode -eq 'Disabled' -or ($jeux -and $n -like 'Xb*') -or ($n -eq 'Fax' -and $s.State -eq 'Running')){ continue }
        $a=[string](Reg-Lire "HKLM:\SYSTEM\CurrentControlSet\Services\$n" 'DelayedAutostart'); try{ Set-Service $n -StartupType Disabled -EA Stop; Garde-Mettre 'Services' $true $n "$($s.StartMode)$(if($a -eq '1'){'+'})"; Stop-Service $n -Force -EA SilentlyContinue; $d+=$global:SERVICES[$n] }catch{} }
    Rep $true $(if($d.Count){"Coupés : $(@($d|Select-Object -Unique) -join ', ')"}else{'Ils étaient déjà coupés'})
}
function Services-Remettre { foreach($g in @(Garde-Liste 'Services' $true)){ if(-not $global:SERVICES.Contains($g.n)){ continue }; $m=if($g.v -like 'Auto*'){'Automatic'}else{'Manual'}; Set-Service $g.n -StartupType $m -EA SilentlyContinue; if($g.v -like '*+'){ New-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$($g.n)" -Name DelayedAutostart -Value 1 -PropertyType DWord -Force|Out-Null }; if($m -eq 'Automatic'){ Start-Service $g.n -EA SilentlyContinue } }; Garde-Oter 'Services' $true }

$global:ACT.disque=@{a={ Disque-Controler }}
$global:ACT.vite=@{u={ $r=Rep $true; $r.noms=@(Demarrage-Couper $false); $r };a={ $r=Rep $true; $r.noms=@(Demarrage-Couper $true); $r }}
$global:ACT.effets=@{u={ Effets-Baisser }}
$global:ACT.serv=@{a={ Services-Couper }}
$global:ACT.remets=@{u={ Demarrage-Remettre $false; Effets-Remettre; Rep $true };a={ Demarrage-Remettre $true; Services-Remettre; Rep $true "Tout est remis comme avant. Redémarrez l'ordinateur quand vous pouvez." }}
