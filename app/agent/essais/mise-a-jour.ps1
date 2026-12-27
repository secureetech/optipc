# Ce que vit un client : OptiPC (ancienne version) déjà installé, puis mise à jour silencieuse vers la nouvelle.
param([string]$avant='2.4.2',[string]$apres='2.4.3') 
$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol='Tls12'
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
New-Item -ItemType Directory -Force resultat|Out-Null
function Photo($n){ $b=[Windows.Forms.Screen]::PrimaryScreen.Bounds; $i=New-Object Drawing.Bitmap $b.Width,$b.Height; $g=[Drawing.Graphics]::FromImage($i); $g.CopyFromScreen(0,0,0,0,$i.Size); $i.Save("$PWD\resultat\$n.png") }
function Poser($v){ $f="$env:TEMP\OptiPC-Setup-$v.exe"; Invoke-WebRequest "https://api.secureetech.com/v1/optipc/download/OptiPC-Setup-$v.exe" -OutFile $f -UseBasicParsing; $s=Get-AuthenticodeSignature $f; Write-Host "$v : $((Get-Item $f).Length) octets, $((Get-FileHash $f).Hash.ToLower()), signature $($s.Status)"; if($s.Status -ne 'Valid'){ throw 'signature' }; $p=Start-Process $f '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -PassThru; if(-not $p.WaitForExit(240000)){ throw 'bloqué' }; Write-Host "code $($p.ExitCode)"; Start-Sleep 25; Write-Host "OptiPC installé : $((Get-Item "$env:ProgramFiles\OptiPC\OptiPC.exe").VersionInfo.FileVersion), lancé : $(@(Get-Process OptiPC -EA SilentlyContinue).Count)" }
Poser $avant; Photo 'avant'
Poser $apres; Photo 'apres'
if((Get-Item "$env:ProgramFiles\OptiPC\OptiPC.exe").VersionInfo.FileVersion -notlike "$apres*"){ throw 'version' }
if(-not (Get-Process OptiPC -EA SilentlyContinue)){ throw 'OptiPC ne tourne pas après la mise à jour' }
# l'Agent virtuel reçu avec OptiPC devient un logiciel à part, sans que le client perde rien
$ag="$env:ProgramFiles\SecureeTech\Agent virtuel\AgentVirtuel.exe"; $lnk="$env:PUBLIC\Desktop\Agent virtuel.lnk"
if(-not (Test-Path $ag)){ throw "l'agent n'est pas installé à part" }; if(Test-Path "$env:ProgramFiles\OptiPC\AgentVirtuel.exe"){ throw 'ancienne copie encore là' }
if(-not (Test-Path $lnk) -or (Test-Path "$env:PUBLIC\Desktop\Agent virtuel SecureeTech.lnk")){ throw 'icônes' }
Get-ScheduledTask 'Agent virtuel*'|ForEach-Object{ Write-Host "$($_.TaskName) : $($_.State), $($_.Principal.UserId)$($_.Principal.GroupId)" }; if(@(Get-ScheduledTask 'Agent virtuel*').Count -ne 2){ throw 'tâches' }
Start-ScheduledTask 'Agent virtuel - Mises a jour'; Start-Sleep 15; Write-Host "mise à jour de l'agent : code $((Get-ScheduledTaskInfo 'Agent virtuel - Mises a jour').LastTaskResult)"
Start-Process explorer.exe "`"$lnk`""; Start-Sleep 20; Photo 'agent'; if(-not (Get-Process AgentVirtuel -EA SilentlyContinue)){ throw "l'agent ne s'ouvre pas" }
Get-Process AgentVirtuel|Stop-Process -Force
# le client enlève OptiPC : l'agent reste
$u=Start-Process "$env:ProgramFiles\OptiPC\unins000.exe" '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -PassThru; $null=$u.WaitForExit(120000); Start-Sleep 8
if(Test-Path "$env:ProgramFiles\OptiPC\OptiPC.exe"){ throw 'OptiPC encore là' }; if(-not (Test-Path $ag) -or -not (Test-Path $lnk)){ throw "l'agent est parti avec OptiPC" }
# il enlève l'icône : une réinstallation ne la remet pas
Remove-Item $lnk; $f="$env:TEMP\ag.exe"; Invoke-WebRequest 'https://api.secureetech.com/v1/agent/download' -OutFile $f -UseBasicParsing; $p=Start-Process $f '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -PassThru; $null=$p.WaitForExit(240000); if(Test-Path $lnk){ throw 'icône remise' }
$e="$env:ProgramData\OptiPC\erreurs.log"; if(Test-Path $e){ Get-Content $e -Tail 20 }
Write-Host 'TOUT EST BON'
