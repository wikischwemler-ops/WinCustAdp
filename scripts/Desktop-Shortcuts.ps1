<#
    Creates desktop icons for Opera, GridCraft, WordCraft, DeckCraft and ScreenCraft if they are missing,
    plus Herunterfahren.bat and Neustart.bat (shutdown /s or /r /t 0 /f, act immediately).
    A shortcut that already points to the program (any name, desktop of the user
    or of all users) counts; existing shortcuts are never changed. The start page
    arguments of Opera are set by manual\Opera-StartseiteBeimStart.ps1.

    To add a program: one line in $Apps (name, exe file name, search folders).
    Undo: delete the .lnk files from the desktop.
    Standalone: .\scripts\Desktop-Shortcuts.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'

$pf = $env:ProgramFiles; $pf86 = ${env:ProgramFiles(x86)}; $la = "$env:LOCALAPPDATA\Programs"
$Apps = @(
    ,@('Opera',     'opera.exe',     @("$la\Opera", "$pf\Opera", "$pf86\Opera"))
    ,@('GridCraft', 'gridcraft.exe', @("$la\ArtCraft\GridCraft", "$pf\ArtCraft\GridCraft", 'C:\tools\GridCraft'))
    ,@('WordCraft', 'wordcraft.exe', @("$la\ArtCraft\WordCraft", "$pf\ArtCraft\WordCraft", 'C:\tools\WordCraft'))
    ,@('DeckCraft', 'deckcraft.exe', @("$la\ArtCraft\DeckCraft", "$pf\ArtCraft\DeckCraft", 'C:\tools\DeckCraft'))
    ,@('ScreenCraft', 'screencraft.exe', @("$la\ScreenCraft", "$la\ArtCraft\ScreenCraft", "$pf\ScreenCraft", "$pf\ArtCraft\ScreenCraft", 'C:\tools\ScreenCraft'))
)

$sh = New-Object -ComObject WScript.Shell
$desktop  = [Environment]::GetFolderPath('Desktop')
$existing = @(foreach ($d in $desktop, "$env:PUBLIC\Desktop") {
    if (Test-Path $d) {
        Get-ChildItem $d -Filter *.lnk -ErrorAction SilentlyContinue | ForEach-Object {
            [pscustomobject]@{ Name = $_.Name; Target = $sh.CreateShortcut($_.FullName).TargetPath }
        }
    }
})

foreach ($a in $Apps) {
    $name, $file, $dirs = $a
    $exe = $dirs | ForEach-Object { Join-Path $_ $file } | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $exe) { Write-Host "  ${name}: not installed - skipped."; continue }
    $have = $existing | Where-Object { [IO.Path]::GetFileName($_.Target) -ieq $file } | Select-Object -First 1
    if ($have) { Write-Host "  ${name}: icon already on the desktop ($($have.Name))."; continue }
    $path = Join-Path $desktop "$name.lnk"
    if ($PSCmdlet.ShouldProcess($path, "Create $name desktop shortcut")) {
        $lnk = $sh.CreateShortcut($path)
        $lnk.TargetPath       = $exe
        $lnk.WorkingDirectory = Split-Path $exe
        $lnk.IconLocation     = "$exe,0"
        $lnk.Save()
        Write-Host "  ${name}: icon created: $path"
    }
}

# --- Shutdown / restart: take effect immediately, no countdown, no confirmation ----
$Bats = @(
    @{ File = 'Herunterfahren.bat'; Cmd = 'shutdown /s /t 0 /f' }
    @{ File = 'Neustart.bat';       Cmd = 'shutdown /r /t 0 /f' }
    # Opera history: closes Opera, deletes only the history files of the Opera Stable profile.
    # Kept: bookmarks, saved passwords/logins, cookies, extensions, open tabs (Sessions), favicons.
    @{ File = 'Opera-Verlauf-loeschen.bat'; Cmd = @(
        'taskkill /f /im opera.exe >nul 2>&1'
        'timeout /t 2 /nobreak >nul'
        'set "P=%APPDATA%\Opera Software\Opera Stable\Default"'
        'for %%F in ("History" "History-journal" "Visited Links" "Top Sites" "Top Sites-journal" "Network Action Predictor" "Network Action Predictor-journal" "Shortcuts" "Shortcuts-journal") do del /f /q "%P%\%%~F" 2>nul'
        'echo Opera-Verlauf geloescht ^(Lesezeichen, Passwoerter und Logins bleiben^).'
        'timeout /t 3 >nul'
    ) -join "`r`n" }
)
foreach ($b in $Bats) {
    $path = Join-Path $desktop $b.File
    if (Test-Path $path) { Write-Host "  $($b.File): already on the desktop."; continue }
    if ($PSCmdlet.ShouldProcess($path, "Create $($b.File)")) {
        Set-Content -LiteralPath $path -Value "@echo off`r`n$($b.Cmd)" -Encoding Ascii
        Write-Host "  $($b.File): created: $path"
    }
}
