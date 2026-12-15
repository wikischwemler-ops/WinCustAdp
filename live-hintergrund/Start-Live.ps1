# Startet den animierten Elektronik-Hintergrund hinter den Desktop-Symbolen (nur Hauptbildschirm).
$ErrorActionPreference = 'Stop'
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
& (Join-Path $dir 'Stop-Live.ps1') -KeepWallpaper

Add-Type -Path (Join-Path $dir 'wallpaper.cs')
Add-Type -AssemblyName System.Windows.Forms
[void][LiveWp]::SetProcessDPIAware()

$chrome = Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'
if (-not (Test-Path $chrome)) { $chrome = Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe' }
if (-not (Test-Path $chrome)) { throw 'Google Chrome ist nicht installiert.' }
$profileDir = Join-Path $env:LOCALAPPDATA 'ElektronikLive\chrome'
$url = ([Uri](Join-Path $dir 'index.html')).AbsoluteUri

$screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$virt = [System.Windows.Forms.SystemInformation]::VirtualScreen

Start-Process $chrome -ArgumentList @(
  "--user-data-dir=`"$profileDir`"", '--kiosk', '--disable-infobars', '--noerrdialogs',
  '--disable-session-crashed-bubble', '--hide-crash-restore-bubble', "`"$url`"",
  "--window-position=$($screen.X),$($screen.Y)", "--window-size=$($screen.Width),$($screen.Height)",
  '--no-first-run', '--no-default-browser-check', '--disable-extensions',
  '--disable-background-timer-throttling', '--disable-renderer-backgrounding',
  '--disable-backgrounding-occluded-windows', '--disable-features=CalculateNativeWinOcclusion'
)

$hwnd = [IntPtr]::Zero
for ($i = 0; $i -lt 60 -and $hwnd -eq [IntPtr]::Zero; $i++) {
  Start-Sleep -Milliseconds 250
  $hwnd = [LiveWp]::FindByTitle('Elektronik Live-Hintergrund')
}
if ($hwnd -eq [IntPtr]::Zero) { throw 'Chrome-Fenster nicht gefunden.' }

$mode = [LiveWp]::Attach($hwnd, $screen.X - $virt.X, $screen.Y - $virt.Y, $screen.Width, $screen.Height)
if ($mode -eq 'none') {
  & (Join-Path $dir 'Stop-Live.ps1') -KeepWallpaper
  throw 'Desktop-Fenster nicht gefunden, Live-Hintergrund wieder beendet.'
}
"Live-Hintergrund aktiv (Weg: $mode)"
