# Tests des garde-fous de la desinstallation (sans toucher au PC : registre et disque simules).
# Lancement : pwsh -NoProfile -File tests/uninstall_guards_test.ps1
try{ $PSStyle.OutputRendering = 'PlainText' }catch{}
$root = Split-Path $PSScriptRoot -Parent
$src = (Get-Content "$root/src/engine/functions.ps1" -Raw) + "`n" + (Get-Content "$root/src/engine/extra.ps1" -Raw) + "`n" + (Get-Content "$root/src/engine/router.ps1" -Raw)
. ([scriptblock]::Create($src))

$env:SystemRoot = 'C:\Windows'; $env:SystemDrive = 'C:'; $env:ProgramFiles = 'C:\Program Files'
${env:ProgramFiles(x86)} = 'C:\Program Files (x86)'; $env:ProgramData = 'C:\ProgramData'
$env:USERPROFILE = 'C:\Users\Marie'; $env:LOCALAPPDATA = 'C:\Users\Marie\AppData\Local'; $env:APPDATA = 'C:\Users\Marie\AppData\Roaming'
$env:PUBLIC = 'C:\Users\Public'

# --- PC simule ---
$script:Installed = @(
    @{id='{AAA}';name='hp smart';loc='C:\Program Files\HP\HP Smart'},
    @{id='{BBB}';name='hp audio control';loc='C:\Program Files\HP\Audio'},
    @{id='{CCC}';name='zoom';loc='C:\Program Files\Zoom'},
    @{id='{CCD}';name='zoom updater';loc='C:\Program Files\Zoom\bin'},
    @{id='{DDD}';name='vlc media player';loc='C:\Program Files\VideoLAN\VLC'},
    @{id='OptiPC_is1';name='optipc';loc='C:\Program Files\OptiPC'}
)
$script:Existing = @(
    'C:\Program Files\HP','C:\Program Files\HP\HP Smart','C:\Program Files\Zoom','C:\Program Files\VideoLAN\VLC',
    'C:\Windows\System32','C:\Users\Marie\Downloads','C:\Users\Marie\AppData\Roaming\Zoom',
    'HKLM:\SOFTWARE\Microsoft','HKLM:\SOFTWARE\VideoLAN\VLC media player','HKCU:\SOFTWARE\Zoom','HKLM:\SOFTWARE\Microsoft\Teams'
) | ForEach-Object { $_.ToLower() }
function Get-OptiInstallLocations { $script:Installed }
function Get-OptiSelfDir { 'C:\Program Files\OptiPC' }
function Get-FolderSize($p){ [long]1048576 }
function Get-MockTarget($a){
    # Premier argument qui n'est pas un nom de parametre ni la valeur de -EA / -Name.
    $skip = $false
    foreach($x in $a){
        if($skip){ $skip = $false; continue }
        $t = [string]$x
        if($t -match '^-(EA|ErrorAction|Name)$'){ $skip = $true; continue }
        if($t -match '^-(LiteralPath|Path)$'){ continue }
        return $t
    }
    ''
}
function Test-Path { $script:Existing -contains (Get-MockTarget $args).ToLower().TrimEnd('\') }
function Join-Path { ([string]$args[0]).TrimEnd('\') + '\' + ([string]$args[1]).TrimStart('\') }
function Get-ItemProperty {
    $p = Get-MockTarget $args
    if($p -match 'CurrentVersion\\Run$' -and $p -match '^HKCU'){
        return [pscustomobject]@{ 'Zoom'='"C:\Program Files\Zoom\bin\Zoom.exe" --background'; 'OneDrive'='"C:\Program Files\Microsoft OneDrive\OneDrive.exe" /background'; 'MicrosoftEdgeAutoLaunch'='"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" --no-startup-window' }
    }
    $null
}
$script:Existing += @('hkcu:\software\microsoft\windows\currentversion\run')

$fail = 0
function Check($label, $got, $want){
    if([string]$got -eq [string]$want){ "  ok   $label" } else { $script:fail++; "  ECHEC $label : obtenu '$got', attendu '$want'" }
}

"Test-SafeToDelete"
Check 'Windows\System32'            (Test-SafeToDelete 'C:\Windows\System32') $false
Check 'Program Files'               (Test-SafeToDelete 'C:\Program Files') $false
Check 'Telechargements'             (Test-SafeToDelete 'C:\Users\Marie\Downloads') $false
Check 'Bureau OneDrive'             (Test-SafeToDelete 'C:\Users\Marie\OneDrive\Bureau') $false
Check 'Documents'                   (Test-SafeToDelete 'C:\Users\Marie\Documents\') $false
Check 'fichier dans Telechargements'(Test-SafeToDelete 'C:\Users\Marie\Downloads\setup.exe') $true
Check 'dossier d un logiciel'       (Test-SafeToDelete 'C:\Program Files\Zoom') $true

"Test-OptiPathUnder"
Check 'meme dossier'                (Test-OptiPathUnder 'C:\Program Files\HP' 'c:\program files\hp\') $true
Check 'sous-dossier'                (Test-OptiPathUnder 'C:\Program Files\HP\x.exe' 'C:\Program Files\HP') $true
Check 'prefixe sans limite'         (Test-OptiPathUnder 'C:\Program Files\HPx\a.exe' 'C:\Program Files\HP') $false

"Get-OptiAppOwnDir (dossier vraiment propre au logiciel)"
Check 'System32 refuse'             (Get-OptiAppOwnDir @{name='Pilote X';id='{X}';installLocation='C:\Windows\System32\'}) ''
Check 'racine C: refusee'           (Get-OptiAppOwnDir @{name='Truc';id='{X}';installLocation='C:\'}) ''
Check 'Program Files refuse'        (Get-OptiAppOwnDir @{name='Truc';id='{X}';installLocation='"C:\Program Files\"'}) ''
Check 'Telechargements refuse'      (Get-OptiAppOwnDir @{name='Portable';id='{X}';installLocation='C:\Users\Marie\Downloads'}) ''
Check 'dossier HP partage refuse'   (Get-OptiAppOwnDir @{name='HP Smart';id='{AAA}';installLocation='C:\Program Files\HP'}) ''
Check 'dossier d OptiPC refuse'     (Get-OptiAppOwnDir @{name='Faux';id='{X}';installLocation='C:\Program Files\OptiPC'}) ''
Check 'chemin relatif refuse'       (Get-OptiAppOwnDir @{name='Faux';id='{X}';installLocation='Zoom'}) ''
Check 'HP Smart : son dossier'      (Get-OptiAppOwnDir @{name='HP Smart';id='{AAA}';installLocation='C:\Program Files\HP\HP Smart\'}) 'C:\Program Files\HP\HP Smart'
Check 'Zoom + Zoom Updater = meme produit' (Get-OptiAppOwnDir @{name='Zoom';id='{CCC}';installLocation='C:\Program Files\Zoom'}) 'C:\Program Files\Zoom'
Check 'variable d environnement'    (Get-OptiAppOwnDir @{name='VLC media player';id='{DDD}';installLocation='%ProgramFiles%\VideoLAN\VLC'}) 'C:\Program Files\VideoLAN\VLC'

"Test-OptiSafeAppRegKey"
Check 'SOFTWARE\Microsoft refuse'   (Test-OptiSafeAppRegKey 'HKLM:\SOFTWARE\Microsoft') $false
Check 'SOFTWARE\Microsoft\Teams refuse' (Test-OptiSafeAppRegKey 'HKCU:\SOFTWARE\Microsoft\Teams') $false
Check 'SOFTWARE\Classes refuse'     (Test-OptiSafeAppRegKey 'HKLM:\SOFTWARE\Classes\Foo') $false
Check 'WOW6432Node\Microsoft refuse'(Test-OptiSafeAppRegKey 'HKLM:\SOFTWARE\WOW6432Node\Microsoft') $false
Check 'WOW6432Node seul refuse'     (Test-OptiSafeAppRegKey 'HKLM:\SOFTWARE\WOW6432Node') $false
Check 'SOFTWARE seul refuse'        (Test-OptiSafeAppRegKey 'HKLM:\SOFTWARE') $false
Check 'SYSTEM refuse'               (Test-OptiSafeAppRegKey 'HKLM:\SYSTEM\CurrentControlSet\Services\Foo') $false
Check 'cle fabricant refusee'       (Test-OptiSafeAppRegKey 'HKLM:\SOFTWARE\Lenovo') $false
Check 'cle du logiciel acceptee'    (Test-OptiSafeAppRegKey 'HKLM:\SOFTWARE\VideoLAN\VLC media player') $true
Check 'cle au nom du logiciel'      (Test-OptiSafeAppRegKey 'HKCU:\SOFTWARE\Zoom') $true
Check 'cle de desinstallation'      (Test-OptiSafeAppRegKey 'Microsoft.PowerShell.Core\Registry::HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\{CCC}') $true
Check 'dossier Uninstall entier refuse' (Test-OptiSafeAppRegKey 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall') $false

"Get-OptiAppTraces"
$t = Get-OptiAppTraces @{name='Zoom';publisher='Zoom Video Communications, Inc.';id='{CCC}';installLocation='C:\Program Files\Zoom';regKey=''} -Light
Check 'Zoom : 2 dossiers'           (@($t.dirs).Count) 2
Check 'Zoom : cle HKCU\SOFTWARE\Zoom' (@($t.keys) -join ',') 'HKCU:\SOFTWARE\Zoom'
Check 'Zoom : 1 entree de demarrage'(@($t.runs | ForEach-Object { $_.name }) -join ',') 'Zoom'
$t = Get-OptiAppTraces @{name='Microsoft Teams';publisher='Microsoft';id='{TTT}';installLocation='';regKey=''} -Light
Check 'Teams : aucune cle Microsoft'(@($t.keys).Count) 0
Check 'Teams : OneDrive et Edge gardes au demarrage' (@($t.runs).Count) 0
Check 'Teams : aucun dossier'       (@($t.dirs).Count) 0
$t = Get-OptiAppTraces @{name='HP Smart';publisher='HP Inc.';id='{AAA}';installLocation='C:\Program Files\HP';regKey=''} -Light
Check 'HP : dossier HP partage non propose' (@($t.dirs).Count) 0
$t = Get-OptiAppTraces @{name='VLC media player';publisher='VideoLAN';id='{DDD}';installLocation='C:\Program Files\VideoLAN\VLC';regKey=''} -Light
Check 'VLC : dossier + cle'         ((@($t.dirs).Count), (@($t.keys) -join ',') -join ' ') '1 HKLM:\SOFTWARE\VideoLAN\VLC media player'
$l = Get-AppLeftovers @{name='VLC media player';publisher='VideoLAN';id='{DDD}';installLocation='C:\Program Files\VideoLAN\VLC';regKey=''}
Check 'residus VLC : compte'        $l.count 2

"Verrou : une seule desinstallation a la fois"
$a = Enter-OptiUninstallLock
Check 'premier verrou obtenu'       $a.ok $true
$rs = [runspacefactory]::CreateRunspace(); $rs.Open()
$ps = [powershell]::Create(); $ps.Runspace = $rs
$busy = $ps.AddScript({ $m = New-Object System.Threading.Mutex($false,'Local\OptiPC_Desinstallation'); $g = $m.WaitOne(0); if($g){ $m.ReleaseMutex() }; $m.Dispose(); $g }).Invoke()[0]
Check 'second appel refuse pendant le premier' $busy $false
Exit-OptiUninstallLock $a
$ps.Commands.Clear()
$free = $ps.AddScript({ $m = New-Object System.Threading.Mutex($false,'Local\OptiPC_Desinstallation'); $g = $m.WaitOne(0); if($g){ $m.ReleaseMutex() }; $m.Dispose(); $g }).Invoke()[0]
Check 'libre apres la fin'          $free $true
$ps.Dispose(); $rs.Dispose()
Check 'reponse occupe'              (Get-OptiUninstallBusyAnswer).busy $true
Check 'Windows Installer libre'     (Test-OptiMsiBusy) $false

""
if($fail){ "RESULTAT : $fail ECHEC(S)"; exit 1 } else { "RESULTAT : tous les tests passent"; exit 0 }
