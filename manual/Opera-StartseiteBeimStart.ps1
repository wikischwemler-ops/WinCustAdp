# Opera opens your own start page (opera-startseite\newtab.html) every time
# it is started from a shortcut: adds the page as start address to every
# Opera shortcut in the Start menu, on the desktop and on the taskbar.
# Tabs from the last session still come back.
# No admin rights needed. Undo: run with -Undo.
param([switch]$Undo)
$ErrorActionPreference = 'Stop'

$page = (Resolve-Path (Join-Path $PSScriptRoot '..\opera-startseite\newtab.html')).Path
$url  = 'file:///' + ($page -replace '\\', '/')
$dirs = @(
    "$env:APPDATA\Microsoft\Windows\Start Menu\Programs"
    "$env:ProgramData\Microsoft\Windows\Start Menu\Programs"
    "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar"
    [Environment]::GetFolderPath('Desktop')
    "$env:PUBLIC\Desktop"
)
$sh = New-Object -ComObject WScript.Shell
$n = 0
foreach ($d in $dirs | Where-Object { Test-Path $_ }) {
    foreach ($f in Get-ChildItem $d -Filter *.lnk -Recurse -ErrorAction SilentlyContinue) {
        $lnk = $sh.CreateShortcut($f.FullName)
        if ($lnk.TargetPath -notmatch '\\Opera\\(opera|launcher)\.exe$') { continue }
        # Drop an earlier start page argument, keep everything else.
        $other = ($lnk.Arguments -replace '"?file:///[^"]*opera-startseite/newtab\.html"?', '').Trim()
        $lnk.Arguments = if ($Undo) { $other } else { ("$other `"$url`"").Trim() }
        $lnk.Save()
        Write-Host "$($f.FullName)"
        Write-Host "   -> opera.exe $($lnk.Arguments)"
        $n++
    }
}
if ($n -eq 0) { Write-Host 'Keine Opera-Verknuepfung gefunden.'; exit 1 }
if ($Undo) { Write-Host 'Opera startet wieder ohne eigene Startseite.' }
else { Write-Host "Fertig: Opera oeffnet beim Start $url" }
