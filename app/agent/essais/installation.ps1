# Installe l'Agent virtuel et OptiPC (non signés), puis regarde ce que voit le client.
$ErrorActionPreference='Stop'; Add-Type -AssemblyName System.Windows.Forms,System.Drawing
function Photo($n){ $b=[Windows.Forms.Screen]::PrimaryScreen.Bounds; $i=New-Object Drawing.Bitmap $b.Width,$b.Height; $g=[Drawing.Graphics]::FromImage($i); $g.CopyFromScreen(0,0,0,0,$i.Size); $i.Save("$PWD\resultat\$n.png") }
function Poser($f){ $p=Start-Process (Resolve-Path $f).Path '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -PassThru; if(-not $p.WaitForExit(240000) -or $p.ExitCode){ throw "$f : $($p.ExitCode)" } }
Get-Process AgentVirtuel -EA SilentlyContinue|Stop-Process -Force
Poser Setup/AgentVirtuel-Setup.exe; Start-Sleep 10
Get-ScheduledTask 'Agent virtuel*'|ForEach-Object{ Write-Host "$($_.TaskName) : $($_.State), $($_.Principal.UserId)$($_.Principal.GroupId), $((Get-ScheduledTaskInfo $_).LastTaskResult)" }
if(@(Get-ScheduledTask 'Agent virtuel*').Count -ne 2){ throw 'tâches absentes' }
Write-Host "bouée lancée : $(@(Get-Process AgentVirtuel -EA SilentlyContinue).Count)"; Photo 'apres-installation'
$d="$env:ProgramData\SecureeTech\Messages"; (Get-Acl $d).Access|ForEach-Object{ Write-Host "  $($_.IdentityReference) $($_.FileSystemRights)" }
"debut=$((Get-Date).ToUniversalTime().AddDays(-9).Ticks)"|Set-Content "$d\dates.txt" -Encoding ascii
# le message dans l'agent (version gratuite)
Start-Process "$env:ProgramFiles\SecureeTech\Agent virtuel\AgentVirtuel.exe"; Start-Sleep 35; Photo 'message-agent'; Get-Content "$d\dates.txt"
if("$(Get-Content "$d\dates.txt")" -notmatch 'dernier='){ throw 'aucun message montré par l''agent' }
Get-Process AgentVirtuel|Stop-Process -Force
"debut=$((Get-Date).ToUniversalTime().AddDays(-9).Ticks)"|Set-Content "$d\dates.txt" -Encoding ascii
Poser Setup/OptiPC-Setup-9.9.9.exe; Start-Sleep 20; if(Test-Path "$env:ProgramFiles\OptiPC\AgentVirtuel.exe"){ throw 'agent dans OptiPC' }
Start-Process "$env:ProgramFiles\OptiPC\OptiPC.exe"; Start-Sleep 60; Photo 'optipc'; Get-Content "$d\dates.txt"
$e="$env:ProgramData\OptiPC\erreurs.log"; if(Test-Path $e){ Get-Content $e -Tail 20 }
Write-Host 'TOUT EST BON'
