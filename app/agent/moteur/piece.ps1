# ===== Est-ce une pièce ou un câble ? Ce que Windows peut en dire, sans rien changer. Les tests à la main sont dans piece.js.
# Un appareil USB que Windows sent mais ne comprend pas porte le numéro 0000 : câble, prise ou pièce abîmés.
function Usb-Muets { @(Get-PnpDevice -PresentOnly -EA SilentlyContinue|Where-Object{ $_.InstanceId -match '^USB\\VID_0000&PID_' }) }
function Pnp-Code($d){ $p=[string]$d.Problem; if($p -match '^\d+$'){ [int]$p }elseif($p -eq 'CM_PROB_FAILED_START'){10}elseif($p -eq 'CM_PROB_FAILED_POST_START'){43}else{0} }

# ── imprimante sur câble : le scanner et l'impression sont deux voies du même appareil ──
$global:MARQUSB='03F0|04A9|04B8|04F9|04E8|043D|0924|0482|132B|04DD|05CA|413C|232B'   # HP, Canon, Epson, Brother, Samsung, Lexmark, Xerox, Kyocera, Konica, Sharp, Ricoh, Dell, Pantum
function Imp-Scan($i){
    $l=@(Get-PnpDevice -PresentOnly -EA SilentlyContinue|Where-Object{ $_.Class -eq 'Image' -and $_.InstanceId -match "^USB\\VID_($($global:MARQUSB))&PID_" })
    $m=@($l|Where-Object{ Meme-Modele "$($i.n) $($i.pil)" ([string]$_.FriendlyName) })[0]; if($m){ $m }elseif($l.Count -eq 1){ $l[0] }
}
# Vrai si le scanner est là, mais que la voie d'impression du même appareil manque.
function Imp-Moitie($i){
    if($i.port -notmatch '^(USB|DOT4)'){ return $false }; if(-not (Imp-Scan $i)){ return $false }
    -not @(Get-PnpDevice -PresentOnly -EA SilentlyContinue|Where-Object{ $_.InstanceId -match '^(USBPRINT|DOT4PRT)\\' -and $_.Status -eq 'OK' }).Count
}
# Retire l'appareil entier (scanner et impression), puis Windows le redécouvre. Vrai si l'impression est revenue.
function Imp-Redecouvrir($i){
    try{ $k='HKLM:\SYSTEM\CurrentControlSet\Services\usbprint'; if((Reg-Lire $k 'Start') -eq 4){ Set-ItemProperty $k Start 3 -Type DWord } }catch{}
    $s=Imp-Scan $i; $v=if($s -and $s.InstanceId -match '^(USB\\VID_\w{4}&PID_\w{4})'){$Matches[1]}
    $l=@(Get-PnpDevice -PresentOnly -EA SilentlyContinue|Where-Object{ ($v -and $_.InstanceId.StartsWith("$v\",[StringComparison]::OrdinalIgnoreCase)) -or $_.InstanceId -match '^USB\\VID_0000&PID_' })
    if($l.Count){ foreach($d in $l){ try{ [void](Appareil-Neuf $d) }catch{} } } else { [void](Executer 'pnputil.exe' '/scan-devices' 60) }
    for($k=0;$k -lt 6;$k++){ if(@(Get-PnpDevice -PresentOnly -EA SilentlyContinue|Where-Object{ $_.InstanceId -match '^(USBPRINT|DOT4PRT)\\' -and $_.Status -eq 'OK' }).Count){ return $true }; Start-Sleep 3 }; $false
}
function Imp-CableDit($i){
    if(Imp-Scan $i){ return "Le scanner de votre $($i.n) répond, mais pas l'impression. J'ai tout remis à neuf dans Windows : le câble est sans doute abîmé." }
    if((Usb-Muets).Count){ return "Windows sent un appareil sur le câble, mais n'arrive pas à lui parler. C'est souvent un câble ou une prise abîmés." }
    "Windows ne voit pas votre $($i.n) sur le câble. Elle est éteinte, ou le câble passe mal."
}

# ── indices, sujet par sujet ──
function Piece-Indices($o){
    $g=[string]$o.g; $e=Get-CimInstance Win32_SystemEnclosure -EA SilentlyContinue|Select-Object -First 1; $r=@{ok=$true;niv='';dit='';lien='';scan=0;portable=[int](@($e.ChassisTypes|Where-Object{ $_ -in 8,9,10,11,12,14,30,31,32 }).Count -gt 0)}
    if($g -eq 'imp'){
        $i=Imp-Choisie $o.imp; if(-not $i){ if((Usb-Muets).Count){ $r.lien='usb'; $r.niv='erreur'; $r.dit='Windows sent un appareil USB, mais n''arrive pas à lui parler.' }; return $r }
        $r.lien=if($i.port -match '^(USB|DOT4)'){'usb'}elseif(Imp-Reseau $i){'reseau'}else{''}
        if($r.lien -eq 'usb'){ if(Imp-Moitie $i){ $r.scan=1; $r.niv='erreur'; $r.dit='Windows voit le scanner, mais pas l''impression.' } elseif((Usb-Muets).Count){ $r.niv='erreur'; $r.dit='Windows sent un appareil USB, mais n''arrive pas à lui parler.' } elseif((Imp-Repond $i) -eq 1){ $r.niv='bon'; $r.dit='Windows voit votre imprimante sur le câble.' } else { $r.niv='absent'; $r.dit='Windows ne voit pas votre imprimante sur le câble.' } }
        elseif($r.lien -eq 'reseau'){ if((Imp-Repond $i) -eq 1){ $r.niv='bon'; $r.dit='Votre imprimante répond sur la box.' }else{ $r.niv='absent'; $r.dit='Votre imprimante ne répond pas sur la box.' } }
        return $r
    }
    if($g -eq 'usb'){ $m=(Usb-Muets).Count; $c=@(Appareil-Casse @('USB','DiskDrive','WPD')|Where-Object{ (Pnp-Code $_) -in 10,43 }).Count; if($m -or $c){ $r.niv='erreur'; $r.dit='Windows sent un appareil USB, mais n''arrive pas à lui parler.' }; return $r }
    $t=@{son=@('MEDIA','carte son');mic=@('Camera','caméra');souris=@('Mouse','souris');pave=@('Mouse','pavé tactile');clav=@('Keyboard','clavier');ecran=@('Display','carte graphique');net=@('Net','carte Wi-Fi');blue=@('Bluetooth','puce Bluetooth')}[$g]; if(-not $t){ return $r }
    $l=@(Appareils @($t[0])|Where-Object{ $_.InstanceId -notmatch '^(ROOT|SWD|BTH\w*)\\' -and ($g -ne 'net' -or $_.FriendlyName -match 'Wi-?Fi|Wireless|802\.11|WLAN') })
    $c=@($l|Where-Object{ $_.Status -eq 'Error' -and (Pnp-Code $_) -in 10,43 })[0]
    if($c){ $r.niv='erreur'; $r.dit="$($c.FriendlyName) répond à Windows par une erreur." } elseif(-not $l.Count){ $r.niv='absent'; $r.dit="Windows ne voit pas de $($t[1])." } else { $r.niv='bon'; $r.dit="Windows voit : $($l[0].FriendlyName). Il ne signale pas d'erreur." }
    $r
}
$global:ACT.piece=@{u={ param($o) Piece-Indices $o }}
$global:REP.i_moitie=@{a={ param($o) $i=Imp-Choisie $o.imp; if(-not (Imp-Redecouvrir $i)){ $r=Rep $false (Imp-CableDit $i); $r.piece='imp'; return $r }; [void](Imp-UsbCorriger $i); $t=Page-Verifier $i.n; Rep $t.ok "L'impression est revenue. $($t.dit)" }}

$global:LIREIMP2=$global:LIRE.imp
$global:LIRE.imp={ param($q)
    $x=& $global:LIREIMP2 $q; if(-not $x.impr){ return $x }; $i=Imp-Choisie $x.impr.n; if($i.port -notmatch '^(USB|DOT4)'){ return $x }
    $vu=@($x.vu)+'i_moitie'; $ko=@($x.ko|Where-Object{ $_ }); $txt=$x.txt
    if(Imp-Moitie $i){ $ko=@('i_moitie')+$ko; $x.impr.vue=1 } elseif($x.impr.vue -eq 0){ $vu+='i_cable'; if((Usb-Muets).Count){ $ko=@('i_cable')+$ko; $x.impr.vue=1 } }
    @{impr=$x.impr;vu=$vu;ko=$ko;txt=$txt}
}
