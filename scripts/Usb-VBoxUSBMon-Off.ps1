<#
    Switches off the VirtualBox USB monitor driver (VBoxUSBMon).

    VBoxUSBMon is a USB filter driver: it sits between every USB device and Windows
    and can add input delay (mouse, keyboard, headset) even when VirtualBox is not
    running. Setting it to "disabled" stops it at the next boot; the running driver
    is stopped now if possible.

    Undo (needed if you use VirtualBox with USB devices):
        sc.exe config VBoxUSBMon start= demand

    Runs automatically in Customize.cmd (elevated); single use: manual\<name>.cmd.
    Standalone: .\scripts\Usb-VBoxUSBMon-Off.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Usb-VBoxUSBMon-Off.ps1 needs administrator rights.'
}

$name = 'VBoxUSBMon'
$svc  = Get-CimInstance Win32_SystemDriver -Filter "Name='$name'" -ErrorAction SilentlyContinue
if (-not $svc) {
    Write-Host "  $name is not installed - nothing to do."
    return
}

Write-Host "  $name : state $($svc.State), start mode $($svc.StartMode)"

if ($svc.StartMode -ne 'Disabled') {
    if ($PSCmdlet.ShouldProcess($name, 'Set start mode to disabled')) {
        & sc.exe config $name start= disabled | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "sc.exe config $name failed (exit code $LASTEXITCODE)." }
        Write-Host '  Start mode set to disabled.'
    }
}

if ($svc.State -eq 'Running') {
    if ($PSCmdlet.ShouldProcess($name, 'Stop driver')) {
        & sc.exe stop $name | Out-Null
        if ($LASTEXITCODE -ne 0) {
            Write-Host '  Driver could not be stopped now (in use) - it stays off after the next restart.' -ForegroundColor Yellow
        } else {
            Write-Host '  Driver stopped.'
        }
    }
}
