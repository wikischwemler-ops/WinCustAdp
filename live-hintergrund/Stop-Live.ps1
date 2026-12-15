# Beendet den animierten Hintergrund und stellt das normale Hintergrundbild wieder her.
param([switch]$KeepWallpaper)
$profileDir = Join-Path $env:LOCALAPPDATA 'ElektronikLive\chrome'
Get-CimInstance Win32_Process -Filter "Name='chrome.exe'" |
  Where-Object { $_.CommandLine -and $_.CommandLine.Contains($profileDir) } |
  ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
if (-not $KeepWallpaper) {
  $dir = Split-Path -Parent $MyInvocation.MyCommand.Path
  Add-Type -Path (Join-Path $dir 'wallpaper.cs') -ErrorAction SilentlyContinue
  $wp = (Get-ItemProperty 'HKCU:\Control Panel\Desktop').WallPaper
  [LiveWp]::RestoreWallpaper($wp)
  'Live-Hintergrund beendet.'
}
