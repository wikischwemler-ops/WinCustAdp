<#
    Opera opens google.de at start and for every new tab (like on the other PC).

    - Copies the extension opera-google-newtab\ to C:\tools\opera-google-newtab
    - Sets "--load-extension=C:\tools\opera-google-newtab https://www.google.de" on every Opera
      shortcut (Start menu, taskbar, desktop) and on Opera's link handler.
    - Leaves shortcuts and the link handler alone that already load the own start page
      (opera-startseite, set by manual\Opera-StartseiteBeimStart.cmd): that start page wins.
      Use -Force to replace it with google.de anyway.
    No admin rights needed for the shortcuts of the user. Opera must be restarted afterwards.
    Undo: .\scripts\Opera-Google-Start.ps1 -Undo
    Runs in Customize.cmd after Desktop-Shortcuts.ps1 (which creates the Opera icon).
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch]$Undo, [switch]$Force)
$ErrorActionPreference = 'Stop'

$src = Join-Path $PSScriptRoot '..\opera-google-newtab'
$ext = 'C:\tools\opera-google-newtab'
$url = 'https://www.google.de'
if (-not $Undo -and $PSCmdlet.ShouldProcess($ext, 'Copy extension')) {
    New-Item -ItemType Directory -Force -Path $ext | Out-Null
    Copy-Item "$src\*" $ext -Force
}

function Get-OtherArgs([string]$a) {
    $a = $a -replace '--load-extension="?[^"]*(opera-startseite|opera-google-newtab)"?', ''
    $a = $a -replace '"?file:///[^"]*opera-startseite/newtab\.html"?', ''
    $a = $a -replace '"?https://www\.google\.de/?"?', ''
    return $a.Trim()
}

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
        if (-not $Undo -and -not $Force -and $lnk.Arguments -match 'opera-startseite') { Write-Host "  $($f.Name): own start page active, skipped"; continue }
        $other = Get-OtherArgs $lnk.Arguments
        $new = if ($Undo) { $other } else { ("$other --load-extension=`"$ext`" `"$url`"").Trim() }
        if ($PSCmdlet.ShouldProcess($f.FullName, "Arguments: $new")) {
            try { $lnk.Arguments = $new; $lnk.Save(); Write-Host "  $($f.Name) -> $new"; $n++ }
            catch { Write-Host "  $($f.Name): not writable (needs admin?) - $($_.Exception.Message)" -ForegroundColor Yellow }
        }
    }
}
# Opera started from a clicked link (not via shortcut) also needs the extension.
foreach ($cls in Get-ChildItem 'HKCU:\Software\Classes' | Where-Object PSChildName -match '^Opera') {
    $key = "$($cls.PSPath)\shell\open\command"
    if (-not (Test-Path $key)) { continue }
    $cmd = (Get-ItemProperty $key).'(default)'
    if ($cmd -notmatch '\\Opera\\(opera|launcher)\.exe') { continue }
    if (-not $Undo -and -not $Force -and $cmd -match 'opera-startseite') { Write-Host "  Link start ($($cls.PSChildName)): own start page active, skipped"; continue }
    $cmd = $cmd -replace ' --load-extension="?[^"]*(opera-startseite|opera-google-newtab)"?', ''
    if (-not $Undo) { $cmd = $cmd -replace ' -- "%1"$', " --load-extension=`"$ext`" -- `"%1`"" }
    if ($PSCmdlet.ShouldProcess($key, "Link start: $cmd")) { Set-ItemProperty $key '(default)' $cmd; Write-Host "  Link start ($($cls.PSChildName))" }
}
if ($n -eq 0) { Write-Host '  No Opera shortcut found.' }
