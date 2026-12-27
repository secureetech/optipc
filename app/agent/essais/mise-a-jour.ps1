# Ce que vit un client : OptiPC (ancienne version) déjà installé, puis mise à jour silencieuse vers la nouvelle.
param([string]$avant='2.4.0',[string]$apres='2.4.1') 
$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue'; [Net.ServicePointManager]::SecurityProtocol='Tls12'
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
New-Item -ItemType Directory -Force resultat|Out-Null
function Photo($n){ $b=[Windows.Forms.Screen]::PrimaryScreen.Bounds; $i=New-Object Drawing.Bitmap $b.Width,$b.Height; $g=[Drawing.Graphics]::FromImage($i); $g.CopyFromScreen(0,0,0,0,$i.Size); $i.Save("$PWD\resultat\$n.png") }
function Poser($v){ $f="$env:TEMP\OptiPC-Setup-$v.exe"; Invoke-WebRequest "https://api.secureetech.com/v1/optipc/download/OptiPC-Setup-$v.exe" -OutFile $f -UseBasicParsing; $s=Get-AuthenticodeSignature $f; Write-Host "$v : $((Get-Item $f).Length) octets, $((Get-FileHash $f).Hash.ToLower()), signature $($s.Status)"; if($s.Status -ne 'Valid'){ throw 'signature' }; $p=Start-Process $f '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -PassThru; if(-not $p.WaitForExit(240000)){ throw 'bloqué' }; Write-Host "code $($p.ExitCode)"; Start-Sleep 25; Write-Host "OptiPC installé : $((Get-Item "$env:ProgramFiles\OptiPC\OptiPC.exe").VersionInfo.FileVersion), lancé : $(@(Get-Process OptiPC -EA SilentlyContinue).Count)" }
Poser $avant; Photo 'avant'
Poser $apres; Photo 'apres'
if((Get-Item "$env:ProgramFiles\OptiPC\OptiPC.exe").VersionInfo.FileVersion -notlike "$apres*"){ throw 'version' }
if(-not (Get-Process OptiPC -EA SilentlyContinue)){ throw 'OptiPC ne tourne pas après la mise à jour' }
$lnk="$env:PUBLIC\Desktop\Agent virtuel SecureeTech.lnk"; if(-not (Test-Path $lnk)){ throw 'icône absente' }
Start-Process explorer.exe "`"$lnk`""; Start-Sleep 20; Photo 'agent'; if(-not (Get-Process AgentVirtuel -EA SilentlyContinue)){ throw "l'agent ne s'ouvre pas" }
# le client enlève l'icône : une réinstallation ne la remet pas
Stop-Process -Name AgentVirtuel -Force; Remove-Item $lnk; Poser $apres; if(Test-Path $lnk){ throw 'icône remise' }
$e="$env:ProgramData\OptiPC\erreurs.log"; if(Test-Path $e){ Get-Content $e -Tail 20 }
Write-Host 'TOUT EST BON'
