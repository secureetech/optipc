# Ouvre la vraie fenêtre et la photographie.
Add-Type -AssemblyName System.Windows.Forms,System.Drawing
$exe=(Resolve-Path seul/AgentVirtuel.exe).Path; $p=Start-Process $exe -PassThru; Start-Sleep 25
function Photo($n){ $b=[Windows.Forms.Screen]::PrimaryScreen.Bounds; $i=New-Object Drawing.Bitmap $b.Width,$b.Height; $g=[Drawing.Graphics]::FromImage($i); $g.CopyFromScreen(0,0,0,0,$i.Size); $i.Save("$PWD\resultat\$n.png"); $g.Dispose(); $i.Dispose() }
Photo 'fenetre1'; $p.Refresh(); if($p.HasExited){ throw "La fenêtre s'est fermée" }; Write-Host "titre : $($p.MainWindowTitle)"
Add-Type -Namespace U -Name W -MemberDefinition '[DllImport("user32.dll")]public static extern bool SetForegroundWindow(IntPtr h);'
[void][U.W]::SetForegroundWindow($p.MainWindowHandle); Start-Sleep 1
[Windows.Forms.SendKeys]::SendWait('{TAB}{TAB}{TAB}{TAB}{TAB}{TAB}{TAB}{TAB}{ENTER}'); Start-Sleep 25; Photo 'fenetre2'

$p.CloseMainWindow()|Out-Null; Start-Sleep 4; if(-not $p.HasExited){ $p.Kill() }
# la bouée de la barre des tâches
Add-Type -Namespace U -Name B -MemberDefinition '[StructLayout(LayoutKind.Sequential)]public struct R{public int g,h,d,b;} [DllImport("user32.dll",CharSet=CharSet.Unicode)]public static extern IntPtr FindWindow(string c,string n); [DllImport("user32.dll")]public static extern bool GetWindowRect(IntPtr h,out R r); [DllImport("user32.dll")]public static extern bool IsWindowVisible(IntPtr h); [DllImport("user32.dll")]public static extern bool SetCursorPos(int x,int y); [DllImport("user32.dll")]public static extern void mouse_event(uint f,int x,int y,int d,int e);'
$k='HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
Write-Host "Windows $([Environment]::OSVersion.Version), TaskbarAl=$((Get-ItemProperty $k).TaskbarAl), TaskbarDa=$((Get-ItemProperty $k).TaskbarDa)"
$b=Start-Process $exe '-bouee' -PassThru; Start-Sleep 6; if($b.HasExited){ throw 'la bouée ne reste pas' }
$h=[U.B]::FindWindow([NullString]::Value,"Bouée de l'Agent virtuel"); $t=[U.B]::FindWindow('Shell_TrayWnd',[NullString]::Value); $r=New-Object U.B+R; $q=New-Object U.B+R; [void][U.B]::GetWindowRect($h,[ref]$r); [void][U.B]::GetWindowRect($t,[ref]$q)
Write-Host "bouée : $($r.g),$($r.h) à $($r.d),$($r.b), visible $([U.B]::IsWindowVisible($h)) ; barre : $($q.g),$($q.h) à $($q.d),$($q.b)"; Photo 'bouee'
if($t -ne [IntPtr]::Zero -and ($r.h -lt $q.h -or $r.b -gt $q.b -or $r.d -le $r.g)){ throw 'bouée hors de la barre' }
[void][U.B]::SetCursorPos(($r.g+$r.d)/2,($r.h+$r.b)/2); Start-Sleep 1; [U.B]::mouse_event(2,0,0,0,0); [U.B]::mouse_event(4,0,0,0,0); Start-Sleep 15; Photo 'bouee-clic'
if(@(Get-Process AgentVirtuel).Count -lt 2){ throw "un clic sur la bouée n'ouvre pas l'agent" }
[U.B]::mouse_event(8,0,0,0,0); [U.B]::mouse_event(16,0,0,0,0); Start-Sleep 2; Photo 'bouee-menu'
$b.Refresh(); Write-Host "mémoire de la bouée : $([int]($b.PrivateMemorySize64/1MB)) Mo, processeur $([int]$b.TotalProcessorTime.TotalMilliseconds) ms"
Get-Process AgentVirtuel | Stop-Process -Force
Write-Host 'BOUEE : TOUT EST BON'
