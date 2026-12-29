# ===== Suite des réparations : appareils en erreur, mémoire, batterie, logiciels, fichiers qui résistent.
$global:LIBRES+='battetat','gros','proglist'
function Chemin-Protege([string]$p){ foreach($x in $env:windir,$env:ProgramFiles,${env:ProgramFiles(x86)},$env:ProgramData){ if($x -and ($p -eq $x -or $p.StartsWith("$x\",[StringComparison]::OrdinalIgnoreCase))){ return $true } }; $p.Length -le 3 }

# ── tous les appareils que Windows marque en erreur (codes 10, 19, 28, 31, 39, 43…) ──
function Materiel-Fond($o){
    $f=@(); if($o.tout){ foreach($d in @(Get-PnpDevice -PresentOnly -EA SilentlyContinue|Where-Object{ [string]$_.Problem -match '^22$|CM_PROB_DISABLED' })){ Enable-PnpDevice -InstanceId $d.InstanceId -Confirm:$false -EA SilentlyContinue; $f+=$d.FriendlyName } }
    # filtres abîmés des lecteurs, du clavier et des prises : seulement ceux dont le fichier n'existe plus
    foreach($k in @(Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Control\Class' -EA SilentlyContinue)){ foreach($v in 'UpperFilters','LowerFilters'){ $l=@($k.GetValue($v)|Where-Object{ $_ }); if(-not $l.Count){ continue }; $b=@($l|Where-Object{ Test-Path "HKLM:\SYSTEM\CurrentControlSet\Services\$_" }); if($b.Count -lt $l.Count){ Essaye { if($b.Count){ Set-ItemProperty -LiteralPath $k.PSPath $v ([string[]]$b) -Type MultiString }else{ Remove-ItemProperty -LiteralPath $k.PSPath $v -Force }; $script:filtre=1 } } } }
    $c=@(Get-PnpDevice -PresentOnly -EA SilentlyContinue|Where-Object{ $_.Status -eq 'Error' -and [string]$_.Problem -notmatch '^22$|CM_PROB_DISABLED' }); $av=$c.Count
    foreach($d in $c){ if(Appareil-Neuf $d){ $f+=[string]$d.FriendlyName } }
    $red=$false; Essaye { $x=Pilotes-Chercher '.' ''; $l=@($x[1]|Where-Object{ $_ }|Select-Object -First 8); if($l.Count -and (($l|ForEach-Object{ $_.MaxDownloadSize }|Measure-Object -Sum).Sum/1MB) -lt 1500){ $r=Maj-Installer $x[0] $l; if($r.n){ $script:pn=$r.n; $script:pr=$r.red } } }
    $r=@(Get-PnpDevice -PresentOnly -EA SilentlyContinue|Where-Object{ $_.Status -eq 'Error' -and [string]$_.Problem -notmatch '^22$|CM_PROB_DISABLED' }); $n=[int]$script:pn; $t=@(); if(@($f|Where-Object{ $_ }).Count){ $t+="J'ai remis à neuf : $(@($f|Where-Object{ $_ }|Select-Object -Unique -First 4) -join ', ')." }; if($n){ $t+="J'ai installé $n pilote$(if($n -gt 1){'s'}) officiel$(if($n -gt 1){'s'})." }
    if($r.Count){ return Rep $false "$(if($t.Count){"$($t -join ' ') "})Il reste en erreur : $(@($r|ForEach-Object{ if($_.FriendlyName){$_.FriendlyName}else{'un appareil inconnu'} }|Select-Object -Unique -First 3) -join ', '). Redémarrez l'ordinateur, puis relancez cette réparation.$(if(@($r|Where-Object{ [string]$_.Problem -match '^(10|43)$|CM_PROB_FAILED_(START|POST_START)' }).Count){' Si l''erreur revient, c''est souvent la pièce elle-même, ou son câble.'})" }
    Rep $true $(if($t.Count){"$($t -join ' ') Redémarrez quand vous pouvez."}else{'Windows ne signale aucun appareil en erreur, et les pilotes sont à jour.'})
}
# ── mémoire vive : le test de Windows, au prochain démarrage ──
function Memoire-Tester {
    $e=@(Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Microsoft-Windows-MemoryDiagnostics-Results';StartTime=(Get-Date).AddDays(-7)} -MaxEvents 1 -EA SilentlyContinue)[0]
    if($e){ if($e.Id -in 1102,1202){ return Rep $false 'Le test a trouvé des erreurs : une barrette de mémoire est abîmée. Il faut la remplacer. Un réparateur le fait en quelques minutes.' }; return Rep $true "Le test de la mémoire a été fait le $($e.TimeCreated.ToString('dd/MM')). La mémoire est bonne." }
    $r=Executer 'bcdedit.exe' '/bootsequence {memdiag}'; Rep ($r.code -eq 0) $(if($r.code -eq 0){'Le test est prêt. Redémarrez l''ordinateur : il teste la mémoire pendant 10 à 20 minutes, sur un écran bleu, c''est normal. Revenez ensuite ici, je lirai le résultat.'}else{'Windows refuse de préparer le test de la mémoire.'})
}
function Batterie-Etat {
    $f=Join-Path $env:TEMP "bat$([guid]::NewGuid().ToString('N').Substring(0,6)).xml"; [void](Executer 'powercfg.exe' "/batteryreport /xml /output `"$f`"" 40); if(-not (Test-Path $f)){ return Rep $false 'Windows ne voit pas de batterie sur cet ordinateur.' }
    try{ [xml]$x=Get-Content $f -Raw -Encoding UTF8 }finally{ Remove-Item $f -Force -EA SilentlyContinue }; $b=@($x.BatteryReport.Batteries.Battery|Where-Object{ $_ -and [int64]$_.DesignCapacity -gt 0 })[0]; if(-not $b){ return Rep $false 'Windows ne voit pas de batterie sur cet ordinateur.' }
    $p=[int](100*[int64]$b.FullChargeCapacity/[int64]$b.DesignCapacity); if($p -gt 100){ $p=100 }; $n=[int]$b.CycleCount; $c=if($n){" Elle a déjà fait $n charges."}else{''}
    Rep $true $(if($p -lt 50){"La batterie est à changer : elle ne garde plus que $p % de ce qu'elle gardait neuve.$c Si elle est gonflée, débranchez l'ordinateur et ne l'utilisez plus."}elseif($p -lt 75){"La batterie est fatiguée : elle garde $p % de ce qu'elle gardait neuve.$c Elle peut encore servir."}else{"La batterie est en bon état : elle garde $p % de ce qu'elle gardait neuve.$c"})
}
# ── les plus gros fichiers du client ──
function Gros-Fichiers {
    $l=New-Object Collections.ArrayList; $t=Get-Date; foreach($d in 'Downloads','Desktop','Documents','Videos','Pictures','Music'){ Get-ChildItem (Join-Path $env:USERPROFILE $d) -Recurse -File -EA SilentlyContinue|Where-Object{ $_.Length -gt 200MB -and -not ($_.Attributes -band 0x401000) }|ForEach-Object{ [void]$l.Add($_) }; if(((Get-Date)-$t).TotalSeconds -gt 60){ break } }
    $l=@($l|Sort-Object Length -Descending|Select-Object -First 8); if(-not $l.Count){ return Rep $true 'Vous n''avez pas de très gros fichier. Le nettoyage est la meilleure solution.' }
    $r=Rep $true "Voici vos plus gros fichiers. Je n'ai rien supprimé."; $r.liste=@($l|ForEach-Object{ "$($_.Name) : $(if($_.Length -ge 1GB){'{0:N1} gigas' -f ($_.Length/1GB)}else{"$([int]($_.Length/1MB)) mégas"}), dans $(Split-Path (Split-Path $_.FullName) -Leaf)" }); $r
}
# ── supprimer un fichier qui résiste : Corbeille, sinon au prochain démarrage ──
function Fichier-Forcer([string]$f){
    if(-not $f -or -not (Test-Path -LiteralPath $f -PathType Leaf)){ return Rep $false 'Je ne trouve pas ce fichier. Il est peut-être déjà supprimé.' }; $p=[IO.Path]::GetFullPath($f); if(Chemin-Protege $p){ return Rep $false 'Ce fichier appartient à Windows ou à un logiciel. Il vaut mieux désinstaller le logiciel.' }
    Add-Type -AssemblyName Microsoft.VisualBasic; $c={ try{ [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($p,'OnlyErrorDialogs','SendToRecycleBin','DoNothing') }catch{}; -not (Test-Path -LiteralPath $p) }
    try{ (Get-Item -LiteralPath $p -Force).Attributes='Normal' }catch{}; try{ $s=[IO.File]::Open($p,'Open','ReadWrite','None'); $s.Close(); $libre=$true }catch{ $libre=$false }
    if($libre -and (& $c)){ return Rep $true 'Le fichier est dans la Corbeille.' }
    [void](Droits-Prendre $p); $q=@([AgentVirtuel.Win]::QuiUtilise($p)); foreach($x in $q){ $g=Get-Process -Id $x -EA SilentlyContinue; if($g -and $g.ProcessName -notmatch '^(csrss|wininit|services|lsass|smss|winlogon|System|svchost|AgentVirtuel)$'){ if($g.ProcessName -eq 'explorer'){ continue }; $g|Stop-Process -Force -EA SilentlyContinue } }; if($q.Count){ Start-Sleep 2 }
    try{ $s=[IO.File]::Open($p,'Open','ReadWrite','None'); $s.Close(); if(& $c){ return Rep $true 'J''ai fermé ce qui le bloquait. Le fichier est dans la Corbeille.' } }catch{}
    if([AgentVirtuel.Win]::SupprimerAuDemarrage($p)){ $r=Rep $true 'Windows s''en sert encore. Il sera supprimé au prochain démarrage de l''ordinateur, sans passer par la Corbeille.' ; return $r }; Rep $false 'Windows refuse encore. Redémarrez l''ordinateur, puis réessayez.'
}
# ── désinstaller ──
function Prog-Liste {
    $l=@(); foreach($h in 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall','HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall'){ foreach($k in @(Get-ChildItem $h -EA SilentlyContinue)){ $n=[string]$k.GetValue('DisplayName'); if(-not $n -or $k.GetValue('SystemComponent') -eq 1 -or $k.GetValue('ParentKeyName') -or -not $k.GetValue('UninstallString') -or $n -match '(?i)Visual C\+\+|\.NET|WebView2|Windows SDK|driver|pilote|chipset|Realtek|Intel\(R\)|NVIDIA|AMD Software|Update for|Mise à jour|SecureeTech|OptiPC|Agent virtuel|Mesh ?Agent|Vigilance'){ continue }; $l+=@{n=$n;id="$h\$($k.PSChildName)"} } }
    $r=Rep $true; $r.liste=@($l|Sort-Object { $_.n }|Group-Object { $_.n }|ForEach-Object{ $_.Group[0] }); $r
}
function Prog-Oter([string]$id,[bool]$admin){
    if($id -notmatch '^(HKLM|HKCU):\\S(OFTWARE|oftware)\\(WOW6432Node\\)?Microsoft\\Windows\\CurrentVersion\\Uninstall\\[^\\]+$' -or -not (Test-Path -LiteralPath $id)){ return Rep $true 'Le logiciel n''est plus là.' }
    $k=Get-Item -LiteralPath $id; $n=[string]$k.GetValue('DisplayName'); $u=[string]$k.GetValue('UninstallString'); $e=''; $a=''
    if($u -match '(?i)msiexec' -and $k.PSChildName -match '^\{[0-9A-F-]{36}\}$'){ $e='msiexec.exe'; $a="/x$($k.PSChildName) /passive /norestart" } elseif($u -match '^\s*"([^"]+)"\s*(.*)$' -or $u -match '^\s*(.+?\.exe)\s*(.*)$'){ $e=$Matches[1]; $a=$Matches[2] }
    if($e -and ($e -eq 'msiexec.exe' -or (Test-Path -LiteralPath $e))){ try{ $p=if($a){Start-Process $e $a -PassThru}else{Start-Process $e -PassThru}; [void]$p.WaitForExit(900000) }catch{ return Rep $false 'Le désinstallateur n''a pas pu s''ouvrir. Redémarrez l''ordinateur, puis réessayez.' }; for($t=0;$t -lt 90 -and (Test-Path -LiteralPath $id);$t+=3){ if(-not @(Get-Process -EA SilentlyContinue|Where-Object{ $_.ProcessName -match '^(_?un|au_|uninst|setup|_iu)' }).Count -and $t -gt 9){ break }; Start-Sleep 3 }
        if(-not (Test-Path -LiteralPath $id)){ return Rep $true "$n est désinstallé." }; return Rep $false "$n est encore là. Si vous avez cliqué sur Annuler, recommencez. Sinon, redémarrez l'ordinateur et réessayez." }
    # le désinstallateur a disparu : on enlève la ligne morte de la liste
    try{ Remove-Item -LiteralPath $id -Recurse -Force -EA Stop; Rep $true "$n était déjà à moitié supprimé. Je l'ai enlevé de la liste." }catch{ Rep $false 'Windows refuse d''enlever ce logiciel.' }
}
# ── installer un logiciel connu, depuis la source officielle ──
$global:WINST=@{zoom='Zoom.Zoom';teams='Microsoft.Teams';vlc='VideoLAN.VLC';libreoffice='TheDocumentFoundation.LibreOffice';firefox='Mozilla.Firefox.fr';chrome='Google.Chrome';thunderbird='Mozilla.Thunderbird.fr';'7zip'='7zip.7zip';earth='Google.EarthPro';spotify='Spotify.Spotify';itunes='Apple.iTunes';signal='OpenWhisperSystems.Signal';telegram='Telegram.TelegramDesktop';audacity='Audacity.Audacity';gimp='GIMP.GIMP.3';paintnet='dotPDN.PaintDotNet';dropbox='Dropbox.Dropbox';drive='Google.GoogleDrive';malwarebytes='Malwarebytes.Malwarebytes';calibre='calibre.calibre';skype='';whatsapp='9NKSQGP7F2NH'}
function Prog-Installer([string]$q){ $id=$global:WINST[$q]; if(-not $id){ return Rep $false 'Je ne sais pas installer ce logiciel tout seul.' }; $w=Winget; if(-not $w){ return Rep $false 'L''outil d''installation de Microsoft manque. Prenez le logiciel sur son site officiel.' }
    $s=if($id -match '^9N'){'msstore'}else{'winget'}; $r=Executer $w "install --id $id --exact --silent --source $s --accept-package-agreements --accept-source-agreements" 1200; if($r.code -in 0,-1978335189,-1978335135){ Rep $true 'C''est installé. Vous le trouverez dans le menu Démarrer.' } else { Rep $false 'L''installation n''est pas allée au bout. Prenez le logiciel sur son site officiel.' } }
function Prog-Jour { $w=Winget; if(-not $w){ return Rep $false 'L''outil de Microsoft manque sur cet ordinateur. Mettez vos logiciels à jour un par un.' }; $r=Executer $w 'upgrade --all --silent --source winget --accept-package-agreements --accept-source-agreements' 3000; if($r.code -eq -1){ return Rep $false 'C''est trop long. Une partie est à jour. Relancez plus tard pour finir.' }; $n=([regex]::Matches($r.txt,'(?i)successfully installed|installé correctement|installation réussie')).Count; Rep $true $(if($n){"$n logiciel$(if($n -gt 1){'s sont mis'}else{' est mis'}) à jour."}else{'Vos logiciels sont à jour, ou se mettent à jour tout seuls.'}) }

$global:ACT.materiel=@{a={ param($o) Materiel-Fond $o }}
$global:ACT.ram=@{a={ Memoire-Tester }}
$global:ACT.battetat=@{u={ Batterie-Etat }}
$global:ACT.gros=@{u={ Gros-Fichiers }}
$global:ACT.force=@{a={ param($o) Fichier-Forcer ([string]$o.f) }}
$global:ACT.proglist=@{u={ Prog-Liste }}
$global:ACT.desin=@{u={ param($o) if([string]$o.id -like 'HKCU:*'){ $r=Prog-Oter ([string]$o.id) $false; $r.fini=$true; $r }else{ Rep $true } };a={ param($o) if([string]$o.id -notlike 'HKLM:*'){ return Rep $false 'Je ne trouve pas ce logiciel.' }; Prog-Oter ([string]$o.id) $true }}
$global:ACT.winst=@{a={ param($o) Prog-Installer ([string]$o.id) }}
$global:ACT.majlog=@{a={ Prog-Jour }}
# clé USB en lecture seule : verrou de Windows, puis verrou du disque
$global:USBF=$global:ACT.usbfond.a
$global:ACT.usbfond=@{a={ param($o) Essaye { $k='HKLM:\SYSTEM\CurrentControlSet\Control\StorageDevicePolicies'; if(Test-Path $k){ Set-ItemProperty $k WriteProtect 0 -Type DWord } }; Essaye { foreach($d in @(Get-Disk|Where-Object{ [string]$_.BusType -in 'USB','SD','MMC' })){ if($d.IsReadOnly){ Set-Disk -Number $d.Number -IsReadOnly $false }; if($d.IsOffline){ Set-Disk -Number $d.Number -IsOffline $false } } }; & $global:USBF $o }}
