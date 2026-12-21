<#
    Switches off USB and input-device power saving permanently.

    Mouse lag or short freezes are often caused by Windows putting the USB port,
    the receiver or the mouse itself to sleep. This script turns that off on
    mains AND battery, in every power plan, and keeps it off:

    - Power plans (all, AC + DC): USB selective suspend disabled,
      USB 3 link power management off
    - Driver-wide: HKLM\...\Services\USB DisableSelectiveSuspend = 1
    - Per device (mouse/keyboard/HID, USB hubs and controllers, Bluetooth):
      "Allow the computer to turn off this device to save power" off, plus the
      device registry flags EnhancedPowerManagementEnabled / SelectiveSuspendEnabled /
      AllowIdleIrpInD3 / DeviceSelectiveSuspended = 0
    - Startup task "WinCustAdp-UsbPowerSaving-Off" (SYSTEM): re-applies the
      per-device settings at every boot, because Windows updates, driver updates
      and newly plugged-in devices switch them back on. Copy of this script in
      %ProgramData%\WinCustAdp.

    A restart is recommended afterwards.

    Undo:
        Unregister-ScheduledTask -TaskName 'WinCustAdp-UsbPowerSaving-Off' -Confirm:$false
        Remove-Item "$env:ProgramData\WinCustAdp\Usb-PowerSaving-Off.ps1"
        Remove-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\USB' -Name DisableSelectiveSuspend
        powercfg /setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 1
        powercfg /setdcvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 1
        powercfg /setactive SCHEME_CURRENT
        Device Manager: tick "Allow the computer to turn off this device" again where wanted.

    Runs automatically in Customize.cmd (elevated); single use: manual\Usb-PowerSaving-Off.cmd.
    Standalone: .\scripts\Usb-PowerSaving-Off.ps1 -WhatIf
    -DevicesOnly: only the per-device part (used by the startup task).
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$DevicesOnly
)

$ErrorActionPreference = 'Stop'

# Log every run to logs\ (next to the repo) or %ProgramData%\WinCustAdp when run by the startup task
$logDir = if ($DevicesOnly) { Join-Path $env:ProgramData 'WinCustAdp' } else { Join-Path (Split-Path $PSScriptRoot -Parent) 'logs' }
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$logFile = Join-Path $logDir ("usb-powersaving-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
try { Start-Transcript -Path $logFile -Force | Out-Null } catch { }
trap {
    Write-Host ("[FAIL] line {0}: {1}" -f $_.InvocationInfo.ScriptLineNumber, $_.Exception.Message) -ForegroundColor Red
    Write-Host $_.InvocationInfo.Line
    try { Stop-Transcript | Out-Null } catch { }
    break
}

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Usb-PowerSaving-Off.ps1 needs administrator rights.'
}

$SubUsb        = '2a737441-1930-4402-8d77-b2bebba308a3'
$UsbSuspend    = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'
$UsbLinkPower  = 'd4e98f31-5ffe-4ce1-be31-1b38b384c009'
$TaskName      = 'WinCustAdp-UsbPowerSaving-Off'

# powercfg writes to stderr for settings a plan does not expose; with
# ErrorActionPreference 'Stop' Windows PowerShell would turn that into an error.
function Invoke-Powercfg {
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { & powercfg.exe @args 2>&1 | Out-Null } finally { $ErrorActionPreference = $old }
}

# --- Power plans -------------------------------------------------------------
if (-not $DevicesOnly) {
    $schemes = @(powercfg /list | Select-String -Pattern '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' -AllMatches |
                 ForEach-Object { $_.Matches[0].Value })
    foreach ($s in $schemes) {
        if ($PSCmdlet.ShouldProcess("Power plan $s", 'USB selective suspend + link power management off (AC and DC)')) {
            foreach ($setting in $UsbSuspend, $UsbLinkPower) {
                # Not every plan exposes the link power setting - errors per value are ignored
                Invoke-Powercfg /setacvalueindex $s $SubUsb $setting 0
                Invoke-Powercfg /setdcvalueindex $s $SubUsb $setting 0
            }
        }
    }
    if ($PSCmdlet.ShouldProcess('Active power plan', 'Re-apply')) { Invoke-Powercfg /setactive SCHEME_CURRENT }
    Write-Host "  Power plans updated: $($schemes.Count) (USB power saving off on mains and battery)"

    # --- Driver-wide switch ---------------------------------------------------
    $usbKey = 'HKLM:\SYSTEM\CurrentControlSet\Services\USB'
    if ($PSCmdlet.ShouldProcess($usbKey, 'DisableSelectiveSuspend = 1')) {
        if (-not (Test-Path $usbKey)) { New-Item -Path $usbKey -Force | Out-Null }
        Set-ItemProperty -Path $usbKey -Name 'DisableSelectiveSuspend' -Value 1 -Type DWord
        Write-Host '  USB selective suspend disabled driver-wide.'
    }
}

# --- Per device: "may switch off to save power" ------------------------------
$changed = 0
foreach ($d in @(Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue)) {
    if (-not $d.Enable) { continue }
    if ($d.InstanceName -notmatch '^(HID|USB|BTH)') { continue }
    if ($PSCmdlet.ShouldProcess($d.InstanceName, 'Do not switch off to save power')) {
        try { Set-CimInstance -InputObject $d -Property @{ Enable = $false }; $changed++ } catch { }
    }
}
Write-Host "  Input/USB/Bluetooth devices set to 'never switch off': $changed"

# --- Per device: idle/suspend flags in the device registry -------------------
$flags = 'EnhancedPowerManagementEnabled', 'SelectiveSuspendEnabled', 'AllowIdleIrpInD3', 'DeviceSelectiveSuspended'
$flagChanges = 0
foreach ($root in 'HKLM:\SYSTEM\CurrentControlSet\Enum\USB', 'HKLM:\SYSTEM\CurrentControlSet\Enum\HID') {
    foreach ($param in @(Get-ChildItem $root -Recurse -ErrorAction SilentlyContinue | Where-Object PSChildName -eq 'Device Parameters')) {
        $props = Get-ItemProperty -Path $param.PSPath -ErrorAction SilentlyContinue
        foreach ($f in $flags) {
            if ($null -ne $props.$f -and $props.$f -ne 0) {
                if ($PSCmdlet.ShouldProcess("$($param.Name)\$f", 'Set to 0')) {
                    try { Set-ItemProperty -Path $param.PSPath -Name $f -Value 0 -Type DWord; $flagChanges++ } catch { }
                }
            }
        }
    }
}
Write-Host "  Device power flags set to 0: $flagChanges"

# --- Keep it that way: startup task -----------------------------------------
if (-not $DevicesOnly) {
    $dir  = Join-Path $env:ProgramData 'WinCustAdp'
    $copy = Join-Path $dir 'Usb-PowerSaving-Off.ps1'
    if ($PSCmdlet.ShouldProcess($TaskName, 'Register startup task (re-applies device settings at boot)')) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        Copy-Item -Path $PSCommandPath -Destination $copy -Force
        $action   = New-ScheduledTaskAction -Execute 'powershell.exe' `
                        -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$copy`" -DevicesOnly"
        $trigger  = New-ScheduledTaskTrigger -AtStartup
        $taskPrin = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
        $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                        -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
        Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
        Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Principal $taskPrin -Settings $settings | Out-Null
        Write-Host "  Startup task '$TaskName' registered ($copy)."
    }
    Write-Host '  Restart recommended.' -ForegroundColor Yellow
}

try { Stop-Transcript | Out-Null } catch { }
