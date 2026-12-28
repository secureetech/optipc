# ===== Un fichier qui ne s'ouvre pas : on regarde ce qu'il est vraiment, puis on l'ouvre, on l'extrait ou on le répare.
Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
$global:DANGER='exe|msi|scr|bat|cmd|com|pif|vbs|vbe|js|jse|wsf|hta|ps1|lnk|jar|iso|img|reg|cpl'
$global:EXTS=@{pdf='PDF';zip='ZIP';rar='RAR';'7z'='7-Zip';docx='Word';xlsx='Excel';pptx='PowerPoint';doc='Office ancien';jpg='photo JPG';png='image PNG';gif='image GIF';heic='photo iPhone';html='page Internet';gz='GZ';odt='LibreOffice';exe='programme'}
function Fich-Octets([string]$f,[int64]$d,[int]$n){ $s=New-Object IO.FileStream $f,([IO.FileMode]::Open),([IO.FileAccess]::Read),([IO.FileShare]'ReadWrite,Delete'); try{ if($d -lt 0){ $d=[math]::Max(0,$s.Length+$d) }; [void]$s.Seek($d,'Begin'); $b=New-Object byte[] $n; $l=$s.Read($b,0,$n); if($l -lt $n){ if($l -le 0){ $b=[byte[]]@() }else{ $b=[byte[]]$b[0..($l-1)] } }; ,$b }finally{ $s.Close() } }
function Fich-Lat($b){ [Text.Encoding]::GetEncoding(28591).GetString($b) }
# Le vrai type, d'après le contenu et non d'après le nom
function Fich-Type([string]$f){
    $b=Fich-Octets $f 0 1100; $t=Fich-Lat $b
    if($t -match '^%PDF-'){ return 'pdf' }; if($t.StartsWith("Rar!",[StringComparison]::Ordinal)){ return 'rar' }; if($t.StartsWith("7z$([char]0xBC)$([char]0xAF)",[StringComparison]::Ordinal)){ return '7z' }; if($t.StartsWith("$([char]0x1F)$([char]0x8B)",[StringComparison]::Ordinal)){ return 'gz' }
    if($t.StartsWith("PK$([char]3)$([char]4)",[StringComparison]::Ordinal) -or $t.StartsWith("PK$([char]5)$([char]6)",[StringComparison]::Ordinal)){ if($t -match 'mimetypeapplication/vnd\.oasis'){ return 'odt' }; $n=@(); try{ $z=[IO.Compression.ZipFile]::OpenRead($f); try{ $n=@($z.Entries|ForEach-Object{ $_.FullName }) }finally{ $z.Dispose() } }catch{}; $j="$($n -join '|')|$t"; if($j -match 'word/'){ return 'docx' }; if($j -match 'xl/'){ return 'xlsx' }; if($j -match 'ppt/'){ return 'pptx' }; return 'zip' }
    if($t.StartsWith("$([char]0xD0)$([char]0xCF)$([char]0x11)$([char]0xE0)",[StringComparison]::Ordinal)){ return 'doc' }; if($t.StartsWith("$([char]0xFF)$([char]0xD8)$([char]0xFF)",[StringComparison]::Ordinal)){ return 'jpg' }; if($t.StartsWith("$([char]0x89)PNG",[StringComparison]::Ordinal)){ return 'png' }; if($t.StartsWith('GIF8',[StringComparison]::Ordinal)){ return 'gif' }; if($t -match '^.{4}ftyp(heic|heix|mif1)'){ return 'heic' }; if($t.StartsWith('MZ',[StringComparison]::Ordinal)){ return 'exe' }
    if($t -match '(?is)^[\s\xEF\xBB\xBF]*(<!doctype html|<html|<head|<script)'){ return 'html' }; if($t.IndexOf('%PDF-',[StringComparison]::Ordinal) -gt 0){ return 'pdf+' }; ''
}
function Fich-Zip([string]$f){ # etat : bon, motdepasse, abime
    $l=@(); try{ $z=[IO.Compression.ZipFile]::OpenRead($f); try{ $l=@($z.Entries|Where-Object{ $_.Name }|ForEach-Object{ $_.FullName }) }finally{ $z.Dispose() } }catch{}
    @{etat=[AgentVirtuel.Zip]::Etat($f,300MB);l=$l}
}
function Sept-Zip { @("$env:ProgramFiles\7-Zip\7z.exe","${env:ProgramFiles(x86)}\7-Zip\7z.exe"|Where-Object{ Test-Path $_ })[0] }
function Fich-Examiner([string]$f){
    if(-not $f -or -not (Test-Path -LiteralPath $f -PathType Leaf)){ return Rep $false 'Je ne trouve pas ce fichier. Il a peut-être été déplacé.' }
    $i=Get-Item -LiteralPath $f -Force; $x=$i.Extension.TrimStart('.').ToLower(); $r=@{ok=$true;nom=$i.Name;type='';etat='bon';dit='';fix='';taille=[int64]$i.Length}
    if($x -in 'crdownload','part','partial','opdownload'){ $r.etat='incomplet'; $r.dit='Le téléchargement n''est pas fini. Attendez la fin, ou téléchargez-le de nouveau.'; return $r }
    if($i.Length -eq 0){ $r.etat='vide'; $r.dit='Ce fichier est vide : il ne contient rien. Téléchargez-le de nouveau, ou demandez à la personne de vous le renvoyer.'; return $r }
    if($i.Attributes -band 0x400000 -or $i.Attributes -band 0x1000){ $r.etat='nuage'; $r.dit='Ce fichier est resté dans OneDrive. Je le fais revenir sur l''ordinateur, puis je l''ouvre.'; $r.fix='ouvrir'; return $r }
    try{ $t=Fich-Type $f }catch{ $r.etat='occupe'; $r.dit='Un autre logiciel utilise ce fichier. Fermez-le, puis recommencez.'; return $r }
    $r.type=$t -replace '\+$',''; $n=$global:EXTS[$r.type]
    if($t -eq 'html' -and $x -notin 'html','htm','mht'){ $r.etat='page'; $r.dit="Ce n'est pas un vrai fichier $($x.ToUpper()) : c'est une page Internet enregistrée par erreur, souvent parce qu'il fallait se connecter. Retournez sur le site, connectez-vous, puis téléchargez-le de nouveau."; return $r }
    if($t -eq 'exe' -and $x -notin 'exe','dll','scr','com','cpl','ocx','sys'){ $r.etat='danger'; $r.dit='Attention : ce fichier se fait passer pour un document, mais c''est un programme. Ne l''ouvrez pas et supprimez-le.'; return $r }
    if($t -eq 'exe' -or $x -in ($global:DANGER -split '\|')){ $r.etat='danger'; $r.dit='C''est un programme, pas un document. Ne l''ouvrez que si vous l''avez téléchargé vous-même sur un site officiel.'; return $r }
    if($t -eq 'pdf+'){ $r.etat='abime'; $r.fix='pdf'; $r.dit='Le début de ce PDF est abîmé. Je peux l''enlever et faire une copie propre.'; return $r }
    if($t -eq 'pdf'){ $q=Fich-Lat (Fich-Octets $f -4096 4096); if($q -notmatch '%%EOF'){ $r.etat='incomplet'; $r.fix='ouvrir'; $r.dit='Il manque la fin de ce PDF : le téléchargement s''est arrêté trop tôt. Téléchargez-le de nouveau. Je peux quand même essayer d''ouvrir ce qui reste.'; return $r }
        if($i.Length -lt 60MB){ $q=Fich-Lat ([IO.File]::ReadAllBytes($f)) }; if($q -match '/Encrypt\s'){ $r.dit='Ce PDF est protégé. S''il demande un mot de passe, c''est la personne qui l''a envoyé qui le connaît. Pour une banque ou un employeur, c''est souvent votre date de naissance ou un numéro de client.'; $r.etat='protege'; $r.fix='ouvrir' } }
    elseif($t -in 'zip','docx','xlsx','pptx'){ $z=Fich-Zip $f; $r.l=@($z.l|Select-Object -First 8); $r.nb=@($z.l).Count
        if($t -eq 'zip'){ if($z.etat -eq 'motdepasse'){ $r.etat='motdepasse'; $r.fix='extraire'; $r.dit='Ce dossier compressé demande un mot de passe. La personne qui l''a envoyé le connaît. Windows ne sait pas l''ouvrir : je peux installer 7-Zip, gratuit, qui vous le demandera.' } elseif($z.etat -eq 'abime'){ $r.etat='abime'; $r.fix='extraire'; $r.dit='Ce dossier compressé est abîmé. Je peux essayer de sauver ce qui est encore bon. Le mieux est de le télécharger de nouveau.' } else { $r.fix='extraire'; $r.dit="C'est un dossier compressé en bon état, avec $($r.nb) fichier$(if($r.nb -gt 1){'s'}). Je peux sortir les fichiers dans un dossier normal, à côté." } }
        elseif($z.etat -eq 'abime'){ $r.etat='abime'; $r.fix='office'; $r.dit="Ce document $n est abîmé. Je peux demander à $n de le réparer et faire une copie." } }
    elseif($t -in 'rar','7z','gz'){ $r.fix='extraire'; $r.dit="C'est un dossier compressé $n. Je peux sortir les fichiers dans un dossier normal, à côté."
        if($i.Name -match '(?i)\.part0*([2-9]|\d\d+)\.rar$'){ $r.etat='morceau'; $r.fix=''; $r.dit='C''est un morceau d''un dossier en plusieurs parties. Mettez toutes les parties dans le même dossier, puis choisissez la première, celle avec « part1 ».' } }
    elseif($t -eq 'doc' -and $x -in 'docx','xlsx','pptx'){ $r.etat='protege'; $r.fix='ouvrir'; $r.dit='Ce document est protégé par un mot de passe, ou il est dans un ancien format. Je l''ouvre avec Office.' }
    $ok=@{docx='docx|docm|dotx';xlsx='xlsx|xlsm|xltx';pptx='pptx|pptm|ppsx|potx';jpg='jpg|jpeg|jfif';zip='zip|cbz|epub|jar|apk|kmz|xps|oxps|vsdx|pages|numbers|key|ods|odp|odg|odt';odt='odt|ods|odp|odg|ott';doc='doc|xls|ppt|msg|pub|dot|pps|xlt|docx|xlsx|pptx|vsd|mpp|msi';heic='heic|heif';gz='gz|tgz'}
    if($t -and $r.etat -eq 'bon' -and $x -notmatch "^($(if($ok[$t]){$ok[$t]}else{$t}))$" -and $n){ $r.etat='nom'; $r.fix='nom'; $r.dit="Ce fichier porte le mauvais nom : c'est en vrai un fichier $n. Je fais une copie avec le bon nom, puis je l'ouvre." }
    if($r.type -eq 'zip' -and $x -match '^(epub|cbz|jar|apk|kmz|xps|oxps|vsdx|pages|numbers|key)$'){ $r.fix='ouvrir'; $r.dit=if($x -in 'pages','numbers','key'){'Ce document vient d''un Mac. Demandez à la personne de l''envoyer en PDF ou en Word.'}else{'Ce fichier est en bon état. Je peux essayer de l''ouvrir.'} }
    if(-not $r.dit){ $r.fix='ouvrir'; $r.dit=if($t){"Ce fichier $n est en bon état. Je peux enlever le blocage des fichiers venus d'Internet, puis l'ouvrir."}else{'Je ne vois rien d''anormal dans ce fichier. Je peux essayer de l''ouvrir.'} }
    $r
}
function Fich-Libre([string]$p){ $d=Split-Path $p; $n=[IO.Path]::GetFileNameWithoutExtension($p); $e=[IO.Path]::GetExtension($p); $x=$p; for($k=2;Test-Path -LiteralPath $x;$k++){ $x=Join-Path $d "$n ($k)$e" }; $x }
function Fich-Associe([string]$ext){ $p=[string](Reg-Lire "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\$ext\UserChoice" 'ProgId'); if(-not $p){ $p=[string](Reg-Lire "Registry::HKEY_CLASSES_ROOT\$ext" '(default)') }; if(-not $p){ return $false }; $c=[string](Reg-Lire "Registry::HKEY_CLASSES_ROOT\$p\shell\open\command" '(default)'); if(-not $c){ return [bool](Test-Path "Registry::HKEY_CLASSES_ROOT\$p\Application") -or $p -like 'AppX*' }; if($c -match '^\s*"([^"]+)"' -or $c -match '^\s*(.+?\.exe)'){ Test-Path ([Environment]::ExpandEnvironmentVariables($Matches[1])) } else { $true } }
function Fich-Ouvrir([string]$f){
    Unblock-File -LiteralPath $f -EA SilentlyContinue; $e=[IO.Path]::GetExtension($f).ToLower()
    if(Fich-Associe $e){ try{ Start-Process -FilePath $f -EA Stop; return Rep $true 'Le fichier est ouvert. Regardez derrière ou à côté de cette fenêtre.' }catch{} }
    if($e -in '.pdf','.jpg','.jpeg','.png','.gif','.svg','.html','.htm'){ $m=App-Chemin 'msedge.exe'; if($m){ Start-Process $m ('"'+$f+'"'); return Rep $true 'Aucun logiciel n''était choisi pour ce fichier. Je l''ai ouvert avec Edge.' } }
    if($e -in '.docx','.doc','.odt','.xlsx','.xls','.ods','.pptx','.ppt'){ return Rep $false "Il manque un logiciel pour lire ce document. LibreOffice est gratuit et l'ouvre très bien : fr.libreoffice.org" }
    Start-Process 'rundll32.exe' ('shell32.dll,OpenAs_RunDLL '+$f); Rep $true 'Windows vous demande avec quel logiciel l''ouvrir. Choisissez-en un dans la liste.'
}
function Fich-Extraire([string]$f){
    $t=Fich-Type $f; $n=[IO.Path]::GetFileNameWithoutExtension($f) -replace '(?i)\.part0*1$|\.tar$',''; $p=Split-Path $f; try{ $z=Join-Path $p ".agent$([guid]::NewGuid().ToString('N').Substring(0,6))"; [IO.File]::WriteAllText($z,''); Remove-Item -LiteralPath $z -Force }catch{ $p=[Environment]::GetFolderPath('Desktop') }
    $d=Fich-Libre (Join-Path $p $n); [void][IO.Directory]::CreateDirectory($d); $et=if($t -eq 'zip'){ (Fich-Zip $f).etat }else{''}; $bon=$false; $s=Sept-Zip
    if($et -eq 'motdepasse' -or ($t -in 'rar','7z' -and -not $s -and (Executer 'tar.exe' "-tf `"$f`"" 60).code -ne 0)){
        if(-not $s){ $w=@(Get-Command winget.exe -EA SilentlyContinue)[0]; if($w){ [void](Executer $w.Source 'install --id 7zip.7zip --exact --silent --source winget --accept-package-agreements --accept-source-agreements' 420); $s=Sept-Zip } }
        if(-not $s){ Remove-Item -LiteralPath $d -Force -EA SilentlyContinue; return Rep $false 'Il faut 7-Zip, un logiciel gratuit, pour ce fichier. Prenez-le sur le site officiel : 7-zip.org' }
        if($et -eq 'motdepasse' -or (Executer $s "t -p- `"$f`"" 300).code -ne 0){ Remove-Item -LiteralPath $d -Force -EA SilentlyContinue; Start-Process (Join-Path (Split-Path $s) '7zFM.exe') ('"'+$f+'"'); return Rep $true '7-Zip est ouvert sur votre fichier. Cliquez sur Extraire, puis tapez le mot de passe si on vous le demande.' } }
    if($t -eq 'zip' -and $et -eq 'bon'){ try{ [IO.Compression.ZipFile]::ExtractToDirectory($f,$d,[Text.Encoding]::GetEncoding(850)); $bon=$true }catch{} }
    if(-not $bon -and $s){ $bon=(Executer $s "x -y -p- -o`"$d`" `"$f`"" 1800).code -eq 0 }
    if(-not $bon){ $bon=(Executer 'tar.exe' "-xf `"$f`" -C `"$d`"" 1800).code -eq 0 }
    $l=@(Get-ChildItem -LiteralPath $d -Recurse -File -Force -EA SilentlyContinue|Where-Object{ $_.Length -gt 0 }); if(-not $l.Count){ Remove-Item -LiteralPath $d -Recurse -Force -EA SilentlyContinue; return Rep $false 'Ce dossier compressé est trop abîmé : je n''ai rien pu sauver. Téléchargez-le de nouveau, ou demandez qu''on vous le renvoie.' }
    Start-Process explorer.exe ('"'+$d+'"'); $w=@($l|Where-Object{ $_.Extension.TrimStart('.') -match "^($($global:DANGER))$" }).Count
    $r=Rep $true "$(if($bon){"$($l.Count) fichier$(if($l.Count -gt 1){'s sont sortis'}else{' est sorti'})"}else{"J'ai sauvé $($l.Count) fichier$(if($l.Count -gt 1){'s'}). Le reste est perdu, et le dernier peut être incomplet"}). Le dossier « $(Split-Path $d -Leaf) » est ouvert.$(if($w){' Attention : il contient un programme. Ne l''ouvrez que si vous connaissez l''envoyeur.'})"; $r.d=$d; $r
}
function Fich-Office([string]$f){
    $t=Fich-Type $f; $c=Fich-Libre (Join-Path (Split-Path $f) ([IO.Path]::GetFileNameWithoutExtension($f)+' (réparé)'+[IO.Path]::GetExtension($f))); $m=[Type]::Missing; $a=$null
    try{ if($t -eq 'docx'){ $a=New-Object -ComObject Word.Application; $a.DisplayAlerts=0; $o=$a.Documents.Open($f,$false,$true,$false,$m,$m,$m,$m,$m,$m,$m,$false,$true); $o.SaveAs2($c); $o.Close($false) }
        elseif($t -eq 'xlsx'){ $a=New-Object -ComObject Excel.Application; $a.DisplayAlerts=$false; $o=$a.Workbooks.Open($f,0,$true,$m,$m,$m,$m,$m,$m,$m,$m,$m,$m,$m,1); $o.SaveAs($c); $o.Close($false) } else { return Fich-Ouvrir $f } }catch{ return Rep $false 'Le document est trop abîmé pour être réparé. Cherchez une autre copie : dans vos mails, sur une clé USB, ou dans les versions précédentes de OneDrive.' }finally{ if($a){ try{ $a.Quit() }catch{}; [void][Runtime.InteropServices.Marshal]::ReleaseComObject($a) } }
    Start-Process -FilePath $c; Rep $true "La copie réparée est ouverte : $(Split-Path $c -Leaf). Vérifiez qu'il ne manque rien. L'original n'a pas été touché."
}
function Fich-Reparer([string]$f){
    $e=Fich-Examiner $f; if(-not $e.ok){ return $e }; if(-not $e.fix){ return Rep $false $e.dit }
    switch($e.fix){
        'extraire'{ return Fich-Extraire $f } 'office'{ return Fich-Office $f }
        'nom'{ $x=@{jpg='jpg'}[$e.type]; if(-not $x){ $x=$e.type }; $c=Fich-Libre ([IO.Path]::ChangeExtension($f,$x)); Copy-Item -LiteralPath $f $c; if($x -in 'zip','rar','7z','gz'){ return Fich-Extraire $c }; $r=Fich-Ouvrir $c; if($r.ok){ $r.dit="J'ai fait une copie avec le bon nom : $(Split-Path $c -Leaf). $($r.dit)" }; return $r }
        'pdf'{ $b=[IO.File]::ReadAllBytes($f); $n=(Fich-Lat ([byte[]]$b[0..([math]::Min(1099,$b.Length-1))])).IndexOf('%PDF-',[StringComparison]::Ordinal); $c=Fich-Libre (Join-Path (Split-Path $f) ([IO.Path]::GetFileNameWithoutExtension($f)+' (réparé).pdf')); $s=[IO.File]::Create($c); try{ $s.Write($b,$n,$b.Length-$n) }finally{ $s.Close() }; $r=Fich-Ouvrir $c; if($r.ok){ $r.dit="La copie propre est ouverte : $(Split-Path $c -Leaf)." }; return $r }
        default{ return Fich-Ouvrir $f } }
}
$global:ACT.fichier=@{u={ param($o) Fich-Examiner ([string]$o.f) }}
$global:ACT.fichierok=@{u={ param($o) Fich-Reparer ([string]$o.f) }}
