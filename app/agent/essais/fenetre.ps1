# Ouvre la vraie fenêtre et la photographie.
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
$exe=(Resolve-Path seul/AgentVirtuel.exe).Path; $p=Start-Process $exe -PassThru; Start-Sleep 25
function Photo($n){ $b=[Windows.Forms.Screen]::PrimaryScreen.Bounds; $i=New-Object Drawing.Bitmap $b.Width,$b.Height; $g=[Drawing.Graphics]::FromImage($i); $g.CopyFromScreen(0,0,0,0,$i.Size); $i.Save("$PWD\resultat\$n.png"); $g.Dispose(); $i.Dispose() }
Photo 'fenetre1'; $p.Refresh(); if($p.HasExited){ throw "La fenêtre s'est fermée" }; Write-Host "titre : $($p.MainWindowTitle)"
Add-Type -Namespace U -Name W -MemberDefinition '[DllImport("user32.dll")]public static extern bool SetForegroundWindow(IntPtr h);'
[void][U.W]::SetForegroundWindow($p.MainWindowHandle); Start-Sleep 1
[Windows.Forms.SendKeys]::SendWait('{TAB}{TAB}{TAB}{TAB}{TAB}{TAB}{TAB}{TAB}{ENTER}'); Start-Sleep 25; Photo 'fenetre2'
if(-not (Test-Path "$([Environment]::GetFolderPath('Desktop'))\Agent virtuel SecureeTech.lnk")){ Write-Host "ATTENTION : pas d'icône sur le bureau" } else { Write-Host 'icône du bureau : OK' }
$p.CloseMainWindow()|Out-Null; Start-Sleep 4; if(-not $p.HasExited){ $p.Kill() }
