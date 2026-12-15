<#
    Dark mode as default for NEW user profiles: writes the theme values into the
    Default User hive (C:\Users\Default\NTUSER.DAT). Existing users are covered by
    registry\Theme-Dark-On.reg (current user only).

    Undo: load the hive and set both values to 1.
    Needs admin rights (Customize.ps1 runs it elevated).
    Standalone: .\scripts\Theme-DarkDefaultUser.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Theme-DarkDefaultUser.ps1 needs administrator rights.'
}

$hive = Join-Path $env:SystemDrive 'Users\Default\NTUSER.DAT'
$key  = 'HKU\DefaultUserTmp'
if (-not (Test-Path $hive)) { Write-Host "  $hive not found - skipped."; return }
if (-not $PSCmdlet.ShouldProcess($hive, 'Set dark mode in Default User hive')) { return }

$ErrorActionPreference = 'Continue'
reg.exe load $key $hive 2>&1 | Out-Null
$loaded = ($LASTEXITCODE -eq 0)
$ErrorActionPreference = 'Stop'
if (-not $loaded) { throw "Could not load $hive (reg load failed)." }

try {
    $path = "$key\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
    foreach ($v in 'AppsUseLightTheme', 'SystemUsesLightTheme') {
        reg.exe add $path /v $v /t REG_DWORD /d 0 /f | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "reg add $v failed (exit code $LASTEXITCODE)." }
    }
    Write-Host '  Dark mode set in Default User hive.'
} finally {
    [gc]::Collect(); [gc]::WaitForPendingFinalizers()
    $ErrorActionPreference = 'Continue'
    reg.exe unload $key 2>&1 | Out-Null
}
