# ===== Imprimantes : état réel, bonne adresse, bon port USB, installation, et réparation complète avec page de test vérifiée.
$global:IMPR='HKLM:\SYSTEM\CurrentControlSet\Control\Print'
$global:SANSPILOTE='IPP Class Driver|Universal Print|WSD|AirPrint'   # pilotes qui ne marchent pas sur un port TCP simple

# ── ce que l'imprimante dit d'elle-même ──
function Imp-Etat($i){
    $h=Imp-Adresse $i; if($h -and (Tcp $h 631 800 -or (Tcp $h 9100 800) -or (Tcp $h 80 800))){ $e=[AgentVirtuel.Imprimante]::Etat($h); if($e){ return $e } }
    $r=@{modele='';papier=$false;bourrage=$false;capot=$false;encre=@();niveaux=@();autre='';source='windows'}
    try{ $w=Imp-Cim $i.n; switch([int]$w.DetectedErrorState){ 4{$r.papier=$true} 6{$r.encre=@('encre')} 7{$r.capot=$true} 8{$r.bourrage=$true} 11{$r.autre='le bac de sortie est plein'} } }catch{}
    try{ $j=[string]((Get-PrintJob -PrinterName $i.n -EA Stop|ForEach-Object{ $_.JobStatus }) -join ' '); if($j -match 'PaperOut'){ $r.papier=$true } }catch{}
    $r
}
# Le blocage qui vient de l'imprimante, avec les mots du client et le bon guide. $null si tout va bien.
function Imp-Blocage($e){
    if($e.bourrage){ return @{t='Du papier est coincé dans l''imprimante';d='Elle attend qu''on le retire. Je vous montre comment, sans la casser.';q='bourrage papier imprimante'} }
    if($e.capot){ return @{t='Un capot de l''imprimante est ouvert';d='Fermez bien tous les capots, jusqu''au clic. Elle repartira toute seule.';q='imprimante capot ouvert'} }
    if($e.papier){ return @{t='L''imprimante n''a plus de papier';d='Remettez des feuilles dans le bac, puis appuyez sur OK sur l''imprimante. Ce qui attend sortira tout seul.';q='imprimante pas de papier'} }
    $n=@($e.encre); if($n.Count){ $x=if($n.Count -eq 1 -and $n[0] -eq 'encre'){"Une cartouche est vide"}elseif($n.Count -eq 1){"La cartouche $($n[0]) est vide"}else{"Les cartouches $($n -join ' et ') sont vides"}; return @{t=$x;d='Beaucoup d''imprimantes refusent d''imprimer avec une cartouche vide, même en noir.';q='changer cartouche encre'} }
    if($e.autre){ return @{t="L'imprimante est bloquée : $($e.autre)";d='Réglez ce point sur l''imprimante. Elle repartira toute seule.';q='imprimante marche plus'} }
}

# ── port USB : le vrai port est écrit à la fin de l'identifiant (…&USB002) ──
function Imp-UsbVrai($i){
    if($i.port -notmatch '^USB\d{3}$'){ return '' }
    $l=@(Get-PnpDevice -PresentOnly -EA SilentlyContinue|Where-Object{ $_.InstanceId -match '^USBPRINT\\.*&(USB\d{3})$' }|ForEach-Object{ @{p=($_.InstanceId -replace '^.*&(USB\d{3})$','$1');m="$($_.FriendlyName) $($_.InstanceId)"} })
    $m=@($l|Where-Object{ Meme-Modele "$($i.n) $($i.pil)" $_.m }); if(-not $m.Count){ if($l.Count -eq 1 -and @((Imprimantes)|Where-Object{ $_.vrai -and $_.port -match '^USB' }).Count -eq 1){ $m=$l }else{ return '' } }
    if(@($m|Where-Object{ $_.p -eq $i.port }).Count){ '' } else { $m[0].p }
}
function Imp-UsbCorriger($i){ $p=Imp-UsbVrai $i; if(-not $p){ return $false }; Set-Printer -Name $i.n -PortName $p -EA Stop; $true }

# ── adresse sur le réseau ──
function Imp-Reseau($i){ [bool]((Imp-Adresse $i) -or $i.port -match '^(WSD|http|ipp|IP_|\d+\.\d+)') }
function Imp-Retrouver($i){ @((Imp-Chercher)|Where-Object{ Meme-Modele "$($i.n) $($i.pil)" $_.m })[0] }
# Donne la nouvelle adresse à Windows. Rend le nom de l'imprimante à utiliser, ou $null.
function Imp-Adresser($i,$m){
    if("$($i.pil)" -match $global:SANSPILOTE -or -not $i.pil){ $n=Imp-Ajouter-Reseau $m $true; if(-not $n){ return $null }; if($n -ne $i.n){ Remove-Printer -Name $i.n -EA SilentlyContinue; try{ Rename-Printer -Name $n -NewName $i.n -EA Stop; $n=$i.n }catch{} }; return $n }
    $p="IP_$($m.ip)"; if(-not (Get-PrinterPort -Name $p -EA SilentlyContinue)){ Add-PrinterPort -Name $p -PrinterHostAddress $m.ip }; Set-Printer -Name $i.n -PortName $p; Imp-SansSnmp $p; $i.n
}
# Windows croit parfois l'imprimante éteinte alors qu'elle répond : c'est la surveillance SNMP du port.
function Imp-SansSnmp([string]$port){ $k="$($global:IMPR)\Monitors\Standard TCP/IP Port\Ports\$port"; if((Test-Path -LiteralPath $k) -and (Reg-Lire $k 'SNMP Enabled') -ne 0){ Set-ItemProperty -LiteralPath $k 'SNMP Enabled' 0 -Type DWord; Restart-Service Spooler -Force -EA SilentlyContinue; Start-Sleep 2 } }

# ── installer une imprimante du réseau : pilote déjà là, sinon le pilote universel de Windows (IPP) ──
function Imp-Nom([string]$m){ $n=($m -replace '(?i)^hewlett-packard','HP' -replace '[\\,!]',' ' -replace '\s+',' ').Trim(); if($n.Length -gt 60){ $n=$n.Substring(0,60).Trim() }; if($n){$n}else{'Imprimante'} }
function Imp-Ajouter-Reseau($m,[bool]$ipp=$false){
    $n=Imp-Nom $m.m; $b=$n; for($k=2;(Get-Printer -Name $n -EA SilentlyContinue);$k++){ $n="$b ($k)" }
    if(-not $ipp){ $d=@(Get-PrinterDriver -EA SilentlyContinue|Where-Object{ $_.Name -notmatch $global:SANSPILOTE -and (Meme-Modele $m.m $_.Name) -and $_.Name -notmatch 'fax' })[0]
        if($d){ $p="IP_$($m.ip)"; if(-not (Get-PrinterPort -Name $p -EA SilentlyContinue)){ Add-PrinterPort -Name $p -PrinterHostAddress $m.ip }; Add-Printer -Name $n -DriverName $d.Name -PortName $p -EA Stop; Imp-SansSnmp $p; return $n } }
    if(-not (Tcp $m.ip 631 1500)){ return $null }
    $av=@(Get-Printer -EA SilentlyContinue|ForEach-Object{ $_.Name })
    foreach($c in 'ipp/print','ipp/printer','ipp'){ $u="http://$($m.ip):631/$c"
        if((Get-Command Add-Printer).Parameters.ContainsKey('IppURL')){ try{ Add-Printer -Name $n -IppURL $u -EA Stop; Start-Sleep 3; if(Get-Printer -Name $n -EA SilentlyContinue){ return $n }; $x=@(Get-Printer -EA SilentlyContinue|Where-Object{ $av -notcontains $_.Name })[0]; if($x){ return $x.Name } }catch{} }
        try{ if(-not (Get-PrinterDriver -Name 'Microsoft IPP Class Driver' -EA SilentlyContinue)){ Add-PrinterDriver -Name 'Microsoft IPP Class Driver' -EA Stop }; Add-Printer -Name $n -PortName $u -DriverName 'Microsoft IPP Class Driver' -EA Stop; if(Get-Printer -Name $n -EA SilentlyContinue){ return $n } }catch{} }
    $null
}
function Imp-Installer {
    [void](Spool-Neuf); [void](Executer 'pnputil.exe' '/scan-devices' 60); Start-Sleep 4
    # par câble : Windows la voit, mais ne l'a pas mise dans la liste
    $u=@(Get-PnpDevice -PresentOnly -EA SilentlyContinue|Where-Object{ $_.InstanceId -like 'USBPRINT\*' })
    if($u.Count -and -not @((Imprimantes)|Where-Object{ $_.vrai -and $_.port -match '^USB' }).Count){ [void](Appareil-Neuf $u[0]); for($k=0;$k -lt 12;$k++){ $i=@((Imprimantes)|Where-Object{ $_.vrai -and $_.port -match '^USB' })[0]; if($i){ $t=Page-Verifier $i.n; return Rep $true "J'ai installé : $($i.n), branchée par câble. $($t.dit)" }; Start-Sleep 5 } }
    $l=@((Imp-Chercher)|Where-Object{ $_.m }); $deja=@((Imprimantes)|Where-Object{ $_.vrai })
    $n=@($l|Where-Object{ $z=$_; -not @($deja|Where-Object{ (Imp-Adresse $_) -eq $z.ip -or (Meme-Modele "$($_.n) $($_.pil)" $z.m) }).Count })
    if(-not $l.Count){ return Rep $false $(if($u.Count){"Windows voit une imprimante sur le câble, mais n'a pas son pilote. Je vous donne le site officiel de la marque."}else{"Je ne trouve aucune imprimante allumée sur votre box. Allumez-la, attendez deux minutes, et vérifiez que son voyant Wi-Fi est fixe. Puis réessayez."}) }
    if(-not $n.Count){ return Rep $true "Votre imprimante est déjà installée : $($deja[0].n)." }
    foreach($m in $n){ $x=$null; try{ $x=Imp-Ajouter-Reseau $m }catch{}; if($x){ $t=Page-Verifier $x; $r=Rep $true "J'ai trouvé et installé : $x. $($t.dit)"; $r.nom=$x; return $r } }
    Rep $false "J'ai trouvé votre $(Imp-Nom $n[0].m), mais elle demande le logiciel de sa marque. Je vous donne le site officiel."
}

# ── service d'impression ──
function Spool-Neuf {
    Stop-Service Spooler -Force -EA SilentlyContinue; Start-Sleep 1
    foreach($d in 'spool','spool\PRINTERS','spool\SERVERS'){ $x="$env:windir\System32\$d"; if(-not (Test-Path $x)){ New-Item -ItemType Directory $x -Force|Out-Null } }
    Get-ChildItem "$env:windir\System32\spool\PRINTERS\*" -Include *.SHD,*.SPL,*.TMP -Force -EA SilentlyContinue|Remove-Item -Force -EA SilentlyContinue
    [void](Executer 'sc.exe' 'failure Spooler reset= 86400 actions= restart/5000/restart/5000/restart/30000')
    Service-Relancer 'Spooler'
}
function Spool-Chutes {
    $d=(Get-Date).AddDays(-14); $n=@(Get-WinEvent -FilterHashtable @{LogName='Application';ProviderName='Application Error';Id=1000;StartTime=$d} -MaxEvents 300 -EA SilentlyContinue|Where-Object{ [string]$_.Properties[0].Value -eq 'spoolsv.exe' })
    @{n=$n.Count;module=$(if($n.Count){[string]$n[0].Properties[3].Value}else{''})}
}
# Chaque pilote tourne à part : s'il plante, il n'arrête plus toute l'impression.
function Spool-Isoler { $k='HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers'; if(-not (Test-Path $k)){ New-Item $k -Force|Out-Null }; Set-ItemProperty $k PrintDriverIsolationExecutionPolicy 1 -Type DWord; Set-ItemProperty $k PrintDriverIsolationOverrideCompat 1 -Type DWord; Spool-Neuf }

# ── page de test, suivie jusqu'au bout ──
function Page-Verifier([string]$nom,[int]$sec=50){
    if(-not (Page-Test $nom)){ return @{ok=$false;dit='Windows refuse d''envoyer la page de test.'} }
    $vu=$false; $t=Get-Date; while(((Get-Date)-$t).TotalSeconds -lt $sec){ Start-Sleep 2; $j=@(Get-PrintJob -PrinterName $nom -EA SilentlyContinue)
        if($j.Count){ $vu=$true; $s=[string]($j|ForEach-Object{ $_.JobStatus }); if($s -match 'PaperOut|UserIntervention' -or ($s -match 'Error|Offline|Blocked' -and ((Get-Date)-$t).TotalSeconds -gt 20)){ $j|Remove-PrintJob -EA SilentlyContinue; return @{ok=$false;dit=$(if($s -match 'PaperOut'){'L''imprimante demande du papier.'}else{'La page de test est restée bloquée.'})} } }
        elseif($vu -or ((Get-Date)-$t).TotalSeconds -gt 8){ return @{ok=$true;dit='La page de test est partie. Regardez si elle sort.'} } }
    $j=@(Get-PrintJob -PrinterName $nom -EA SilentlyContinue); if([string]($j|ForEach-Object{ $_.JobStatus }) -match 'Printing'){ return @{ok=$true;dit='La page de test est en train de sortir.'} }
    $j|Remove-PrintJob -EA SilentlyContinue; @{ok=$false;dit='La page de test ne part pas.'}
}

# ── tout réparer, dans l'ordre, jusqu'à ce que la page de test parte ──
function Imp-Fond($nom){
    $i=Imp-Choisie $nom; if(-not $i){ return Imp-Installer }; if($i.partage){ return Rep $false "Cette imprimante est partagée par un autre ordinateur : $($i.n). Allumez cet ordinateur-là, puis réessayez." }
    $f=New-Object Collections.ArrayList; $c=Spool-Chutes; if($c.n -ge 2){ $ok=Spool-Isoler; [void]$f.Add('J''ai isolé le pilote qui faisait tomber l''impression.') } else { $ok=Spool-Neuf }
    if(-not $ok){ return Rep $false "Le service d'impression de Windows refuse de démarrer. Redémarrez l'ordinateur, puis relancez cette réparation." }; [void]$f.Add('J''ai vidé ce qui était bloqué et relancé l''impression.')
    try{ Pause-Oter $i.n }catch{}; if($i.port -match '^USB' -and (Imp-UsbCorriger $i)){ [void]$f.Add('J''ai remis la bonne prise USB dans Windows.'); $i=Imp-Choisie $i.n }
    $e=Imp-Repond $i
    if($e -ne 1 -and (Imp-Reseau $i)){ $m=Imp-Retrouver $i; if($m){ $n=Imp-Adresser $i $m; if($n){ [void]$f.Add('J''ai corrigé son adresse sur le Wi-Fi.'); $i=Imp-Choisie $n; $e=1 } } elseif($e -eq 0){ $z=Reseau-Ici; $h=Imp-Adresse $i
            return Rep $false $(if($z -and $h -and $h -match '^\d' -and $h.Substring(0,$h.LastIndexOf('.')) -ne $z.ip.Substring(0,$z.ip.LastIndexOf('.'))){"Windows est prêt, mais votre $($i.n) n'est pas sur le même Wi-Fi que l'ordinateur. Reliez-la à votre box depuis son écran, puis réessayez."}else{"Windows est prêt, mais votre $($i.n) ne répond pas sur la box. Éteignez-la, attendez dix secondes, rallumez-la, attendez deux minutes, puis réessayez."}) } }
    if($i.port -match '^(USB|DOT4)' -and ($e -eq 0 -or (Imp-Moitie $i))){ if(Imp-Redecouvrir $i){ [void]$f.Add('J''ai fait redécouvrir l''imprimante à Windows.'); if(Imp-UsbCorriger $i){ $i=Imp-Choisie $i.n } } else { $r=Rep $false "$(Imp-CableDit $i) Vérifions ensemble si c'est le câble."; $r.piece='imp'; return $r } }
    $a=Imp-Adresse $i; if($a){ Imp-SansSnmp $i.port }
    $b=Imp-Blocage (Imp-Etat $i); if($b){ $r=Rep $false "$($b.t). $($b.d)"; $r.guide=$b.q; return $r }
    try{ if([string](Get-PrintConfiguration -PrinterName $i.n -EA Stop).PaperSize -eq 'Letter'){ Set-PrintConfiguration -PrinterName $i.n -PaperSize A4; [void]$f.Add('J''ai réglé le papier sur A4.') } }catch{}
    $t=Page-Verifier $i.n
    if(-not $t.ok){ $r=Pilote-Neuf @{g='imp';imp=$i.n;sanstest=1}; if($r.ok){ [void]$f.Add('J''ai remis son pilote à neuf.') }; $j=Imp-Choisie $i.n; if($j){ $i=$j; $t=Page-Verifier $i.n } }
    if(-not $t.ok -and $a -and "$($i.pil)" -notmatch $global:SANSPILOTE){ $n=$null; try{ $n=Imp-Ajouter-Reseau @{ip=$a;m=$i.n} $true }catch{}; if($n){ $t2=Page-Verifier $n; if($t2.ok){ [void]$f.Add("J'ai ajouté une deuxième voie, avec le pilote de Windows : $n."); $t=$t2; $i=@{n=$n} } else { Remove-Printer -Name $n -EA SilentlyContinue } } }
    $r=Rep $t.ok "$($f -join ' ') $($t.dit)$(if(-not $t.ok){' Windows est remis à neuf : il reste à vérifier ' + $(if($i.port -match '^USB'){'le câble et l''imprimante.'}else{'l''imprimante elle-même.'})})"; if(-not $t.ok){ $r.piece='imp' }; $r.nom=$i.n; $r
}

# ── contrôles ajoutés au diagnostic ──
$global:LIREIMP=$global:LIRE.imp
$global:LIRE.imp={ param($q)
    $x=& $global:LIREIMP $q; $r=$x.impr; if(-not $r){ return $x }
    $i=Imp-Choisie $r.n; $vu=[Collections.ArrayList]@($x.vu); $ko=[Collections.ArrayList]@($x.ko|Where-Object{ $_ }); $txt=$x.txt
    try{ $c=Spool-Chutes; [void]$vu.Add('i_crash'); if($c.n -ge 2 -and (Reg-Lire 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\Printers' 'PrintDriverIsolationOverrideCompat') -ne 1){ [void]$ko.Add('i_crash'); $txt.i_crash=@{d="$($c.n) pannes en deux semaines. Le fautif : $($c.module)."} } }catch{}
    if($i.port -match '^USB'){ [void]$vu.Add('i_usb'); if(Imp-UsbVrai $i){ [void]$ko.Add('i_usb'); $r.vue=1 } }
    if($r.service -and $ko -notcontains 'i_port' -and $r.vue -eq 0 -and -not (Imp-Adresse $i) -and (Imp-Reseau $i)){ $m=Imp-Retrouver $i; if($m){ $r.vue=1; $r.ip=$m.ip; [void]$vu.Add('i_port'); [void]$ko.Add('i_port') } }
    if($r.vue -eq 0){ $z=Reseau-Ici; $h=Imp-Adresse $i; if($z -and $h -match '^(\d+\.\d+\.\d+)\.\d+$' -and $Matches[1] -ne $z.ip.Substring(0,$z.ip.LastIndexOf('.'))){ [void]$vu.Add('i_wifi'); [void]$ko.Add('i_wifi') } }
    elseif($r.service -and $ko -notcontains 'i_usb'){ try{ $e=Imp-Etat $i; if($ko -contains 'i_port' -and $r.ip){ $z=[AgentVirtuel.Imprimante]::Etat($r.ip); if($z){ $e=$z } }; [void]$vu.Add('i_etat'); $r.niveaux=@($e.niveaux) -join ', '; $b=Imp-Blocage $e; if($b){ [void]$ko.Add('i_etat'); $txt.i_etat=$b } }catch{} }
    @{impr=$r;vu=@($vu);ko=@($ko);txt=$txt}
}
$global:REP.i_serv=@{a={ Rep (Spool-Neuf) }}
$global:REP.i_file=@{a={ Rep (Spool-Neuf) }}
$global:REP.i_crash=@{a={ Rep (Spool-Isoler) 'Chaque pilote tourne maintenant à part. S''il plante, il n''arrête plus l''impression.' }}
$global:REP.i_usb=@{a={ param($o) $i=Imp-Choisie $o.imp; if(-not (Imp-UsbCorriger $i)){ return Rep $false 'Je ne retrouve plus l''imprimante sur le câble. Rebranchez-la, puis recommencez.' }; $t=Page-Verifier $i.n; Rep $t.ok "La bonne prise est choisie. $($t.dit)" }}
$global:REP.i_port=@{a={ param($o) $i=Imp-Choisie $o.imp; $m=Imp-Retrouver $i; if(-not $m){ return Rep $false "Je n'ai pas retrouvé l'imprimante sur le Wi-Fi." }; $n=Imp-Adresser $i $m; if(-not $n){ return Rep $false 'Windows refuse la nouvelle adresse. Essayez la réparation complète de l''imprimante.' }; $t=Page-Verifier $n; Rep $t.ok "L'adresse est corrigée. $($t.dit)" }}
$global:ACT.file=@{a={ param($o) $i=Imp-Choisie $o.imp; if(-not (Spool-Neuf)){ return Rep $false "Le service d'impression refuse de redémarrer." }; if(-not $i){ return Rep $true "L'impression est relancée." }; Pause-Oter $i.n; if((Imp-Repond $i) -eq 0){ return Rep $false "J'ai tout débloqué, mais votre imprimante ne répond pas. Vérifiez qu'elle est allumée." }; $b=Imp-Blocage (Imp-Etat $i); if($b){ $r=Rep $false "J'ai tout débloqué. $($b.t). $($b.d)"; $r.guide=$b.q; return $r }; $t=Page-Verifier $i.n; Rep $t.ok $t.dit }}
$global:ACT.impfond=@{a={ param($o) Imp-Fond $o.imp }}
$global:ACT.impajout=@{a={ Imp-Installer }}
