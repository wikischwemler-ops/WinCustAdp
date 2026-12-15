<#
    Sets the PC to maximum performance while it is on mains power (AC):

    - Power plan "Ultimate Performance" (fallback: "High performance"), windows power mode "best performance"
    - CPU 100 % minimum and maximum, boost aggressive, active cooling, efficiency preference 0
    - Never sleep, hibernate, switch off the display or the hard disk on AC; closing the lid does nothing
    - USB: selective suspend off, USB 3 link power management off
    - PCI Express link state power management off, Wi-Fi adapter on maximum performance
    - Every device that offers "Allow the computer to turn off this device to save power"
      (USB hubs, keyboard, mouse, Bluetooth, network ...) gets that option switched off

    Only the AC values change; battery settings stay as they are.
    The current plan is exported to backups\power-<timestamp>.pow first.
    Expect more heat and fan noise.

    Undo: powercfg /import "<backups\power-....pow>" and activate it with powercfg /setactive <guid>,
    or switch the plan in Settings > System > Power.

    Runs automatically in Customize.cmd (elevated); single use: manual\<name>.cmd.
    Standalone: .\scripts\Power-MaxPerformance.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'

# Windows PowerShell 5.1 turns native stderr output into a terminating error under
# $ErrorActionPreference = 'Stop'. powercfg writes to stderr for settings a PC does not
# offer, so run it with errors tolerated and check $LASTEXITCODE instead.
function Invoke-Powercfg {
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { & powercfg @args 2>&1 | Out-Null } finally { $ErrorActionPreference = $old }
}

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Power-MaxPerformance.ps1 needs administrator rights.'
}

# Setting GUIDs (powercfg aliases are not available for all of them)
$SubSleep   = '238c9fa8-0aad-41ed-83f4-97be242c8f20'
$SubVideo   = '7516b95f-f776-4464-8c53-06167f40cc99'
$SubDisk    = '0012ee47-9041-4b5d-9b77-535fba8b1442'
$SubProc    = '54533251-82be-4824-96c1-47b60b740d00'
$SubPci     = '501a4d13-42af-4429-9fd1-a8218c268e20'
$SubUsb     = '2a737441-1930-4402-8d77-b2bebba308a3'
$SubWifi    = '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1'
$SubButtons = '4f971e89-eebd-4455-a8de-9e59040e7347'

$Settings = @(
    ,@($SubSleep, '29f6c1db-86da-48c5-9fdb-f2b67b1f44da', 0, 'Sleep after: never')
    ,@($SubSleep, '9d7815a6-7ee4-497e-8888-515a05f02364', 0, 'Hibernate after: never')
    ,@($SubSleep, '94ac6d29-73ce-41a6-809f-6363ba21b47e', 0, 'Hybrid sleep: off')
    ,@($SubVideo, '3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e', 0, 'Display off after: never')
    ,@($SubDisk,  '6738e2c4-e8a5-4a42-b16a-e040e769756e', 0, 'Hard disk off after: never')
    ,@($SubProc,  '893dee8e-2bef-41e0-89c6-b55d0929964c', 100, 'CPU minimum 100 %')
    ,@($SubProc,  'bc5038f7-23e0-4960-96da-33abaf5935ec', 100, 'CPU maximum 100 %')
    ,@($SubProc,  'be337238-0d82-4146-a960-4f3749d470c7', 2,   'CPU boost: aggressive')
    ,@($SubProc,  '94d3a615-a899-4ac5-ae2b-e4d8f634367f', 1,   'Cooling: active')
    ,@($SubProc,  '36687f9e-e3a5-4dbf-b1dc-15eb381c6863', 0,   'Energy performance preference: performance')
    ,@($SubPci,   'ee12f906-d277-404b-b6da-e5fa1a576df5', 0,   'PCI Express link state: off')
    ,@($SubUsb,   '48e6b7a6-50f5-4782-a5d4-53bb8f07e226', 0,   'USB selective suspend: disabled')
    ,@($SubUsb,   'd4e98f31-5ffe-4ce1-be31-1b38b384c009', 0,   'USB 3 link power management: off')
    ,@($SubWifi,  '12bbebe6-58d6-4636-95bb-3217ef867c1a', 0,   'Wi-Fi power saving: maximum performance')
    ,@($SubButtons, '5ca83367-6e45-459f-a27b-476b1d01c936', 0, 'Lid close on AC: do nothing')
)

# --- Backup ------------------------------------------------------------------
$active = (& powercfg /getactivescheme) -replace '.*:\s*([0-9a-fA-F-]{36}).*', '$1'
$backupDir = Join-Path $PSScriptRoot '..\backups'
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
$backup = Join-Path $backupDir ("power-{0}.pow" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
if ($PSCmdlet.ShouldProcess($backup, 'Export current power plan')) {
    Invoke-Powercfg /export $backup $active
    Write-Host "  Backup: $backup"
}

# --- Power plan --------------------------------------------------------------
$ultimate = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
$high     = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
$scheme   = $null
if ($PSCmdlet.ShouldProcess('Power plan', 'Activate Ultimate Performance')) {
    $list = (& powercfg /list) -join "`n"
    if ($list -notmatch '(?i)Ultimate|H.chstleistung') {
        Invoke-Powercfg /duplicatescheme $ultimate
        $list = (& powercfg /list) -join "`n"
    }
    $m = [regex]::Match($list, '(?im)^.*?:\s*([0-9a-f-]{36})\s+\((Ultimate Performance|H.chstleistung|Maximale Leistung)[^)]*\)')
    if ($m.Success) { $scheme = $m.Groups[1].Value } else {
        Write-Host '  Ultimate Performance not available - using High performance.' -ForegroundColor Yellow
        $scheme = $high
    }
    Invoke-Powercfg /setactive $scheme
    if ($LASTEXITCODE -ne 0) { throw "powercfg /setactive $scheme failed (exit code $LASTEXITCODE)." }
    Write-Host "  Power plan active: $scheme"
    Invoke-Powercfg /overlaysetactive OVERLAY_SCHEME_MAX   # Windows power mode "best performance" (22H2+)
}

# --- AC settings -------------------------------------------------------------
foreach ($s in $Settings) {
    $sub, $setting, $value, $label = $s
    if (-not $PSCmdlet.ShouldProcess($label, 'Set (AC)')) { continue }
    Invoke-Powercfg /setacvalueindex SCHEME_CURRENT $sub $setting $value
    if ($LASTEXITCODE -eq 0) {
        Write-Host "  [OK]   $label"
    } else {
        Write-Host "  [skip] $label (not offered by this PC)" -ForegroundColor Yellow
    }
}
if ($PSCmdlet.ShouldProcess('Power plan', 'Apply')) { Invoke-Powercfg /setactive SCHEME_CURRENT }

# --- Per-device power management ---------------------------------------------
# "Allow the computer to turn off this device to save power" - off for every device
$changed = 0
foreach ($d in @(Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue)) {
    if (-not $d.Enable) { continue }
    if ($PSCmdlet.ShouldProcess($d.InstanceName, 'Disable power saving for device')) {
        try { Set-CimInstance -InputObject $d -Property @{ Enable = $false }; $changed++ } catch { }
    }
}
Write-Host "  Devices set to 'never switch off to save power': $changed"
