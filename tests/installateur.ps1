# Compile un installateur avec un faux programme, le lance comme un client et vérifie ce qui est installé.
param([string]$Iss, [string]$Soi, [string]$Mode)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$ids = [ordered]@{ optipc = '{8E5B2C41-7D3A-4F6B-9A1E-3C7D5F20B914}'; pdf = '{6E2C1B4A-8D3F-4F0B-9C7E-5A1D2E3F4B60}'
  recovery = '{B3F5A2C8-61D4-4E7A-9C2B-7D18E0A4F5C3}'; agent = '{5D0A7C1E-93B4-4E0B-8B1C-6A41F2C7D9A3}' }
New-Item -ItemType Directory -Force build, publish, captures | Out-Null
foreach ($f in 'build/OptiPC.exe','build/OptiPCDemarrage.exe','build/AgentVirtuel.exe','build/Microsoft.Web.WebView2.Core.dll','build/Microsoft.Web.WebView2.WinForms.dll','build/WebView2Loader.dll','publish/SecureeTechPDF.exe','publish/SecureeTechRecovery.exe') { Copy-Item C:\Windows\System32\whoami.exe $f }
'<configuration/>' | Set-Content build/OptiPC.exe.config
Copy-Item C:\Windows\System32\whoami.exe installer/MicrosoftEdgeWebview2Setup.exe
if (-not (Test-Path app/agent/agent.ico) -and (Test-Path installer/OptiPC.ico)) { New-Item -ItemType Directory -Force app/agent | Out-Null; Copy-Item installer/OptiPC.ico app/agent/agent.ico }
choco install innosetup -y --no-progress | Out-Null
$iscc = Get-ChildItem "C:\Program Files (x86)\Inno Setup*\ISCC.exe", "C:\Program Files\Inno Setup*\ISCC.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
& $iscc.FullName /DAppVersion=9.9.9 $Iss
if ($LASTEXITCODE) { throw 'Compilation échouée' }
function Photo($n) { $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds; $i = New-Object Drawing.Bitmap $b.Width, $b.Height
  [Drawing.Graphics]::FromImage($i).CopyFromScreen(0, 0, 0, 0, $i.Size); $i.Save("$PWD\captures\$Soi-$Mode-$n.png") }
Add-Type -Name Souris -Namespace Essai -MemberDefinition '[DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, System.UIntPtr e);'
function Clic($x, $y) { [Windows.Forms.Cursor]::Position = New-Object Drawing.Point $x, $y; [Essai.Souris]::mouse_event(2, 0, 0, 0, [UIntPtr]::Zero); [Essai.Souris]::mouse_event(4, 0, 0, 0, [UIntPtr]::Zero); Start-Sleep 1 }
function La($id) { (Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\${id}_is1") -or (Test-Path "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\${id}_is1") }
$exe = (Get-ChildItem Setup/*.exe | Select-Object -First 1).FullName
$log = "$PWD\captures\$Soi-$Mode.log"
if ($Mode -eq 'silencieux') { (Start-Process $exe "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LOG=`"$log`"" -PassThru).WaitForExit(120000) | Out-Null }
else {
  $sh = New-Object -ComObject WScript.Shell
  function Touche($t) { $w = Get-Process | Where-Object { $_.MainWindowTitle -like 'Installation*' } | Select-Object -First 1
    if ($w) { $sh.AppActivate($w.Id) | Out-Null }; Start-Sleep -Milliseconds 500; [Windows.Forms.SendKeys]::SendWait($t); Start-Sleep 2 }
  Start-Process $exe "/LOG=`"$log`""; Start-Sleep 8; Photo 1
  if ($Mode -eq 'personnalisee') { Clic 260 286; Photo 2; 1..4 | ForEach-Object { Touche '{ENTER}'; Photo "suite$_" }; Start-Sleep 20 }
  else { Touche '{ENTER}'; Start-Sleep 3; Photo 2; $n = 0
    while ($n++ -lt 40 -and ($ids.Values | Where-Object { -not (La $_) })) { Start-Sleep 5; if ($n -in 2, 5) { Photo "cours$n" } }; Start-Sleep 8 }
  Photo 'fin'
}
$ko = $false
foreach ($k in $ids.Keys) { $vu = La $ids[$k]; $attendu = ($k -eq $Soi) -or ($Mode -eq 'recommandee'); Write-Host "$k installe=$vu attendu=$attendu"; if ($vu -ne $attendu) { $ko = $true } }
if ($ko) { throw 'Résultat inattendu' }
