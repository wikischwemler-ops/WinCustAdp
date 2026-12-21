<#
    Mouse lag diagnosis - reads only, changes nothing.

    Collects: system and graphics driver, pointing devices (USB, receiver,
    Bluetooth), devices with problems, USB power saving state (plan, driver,
    per device), mouse settings, USB/HID/Bluetooth/graphics/hardware errors of the
    last 3 days, top CPU processes and interrupt/DPC load over 5 seconds.

    Best run while the mouse is lagging. Elevated for the event log:
        manual\Mouse-Diagnose.cmd
    Result: logs\mouse-diagnose-<timestamp>.txt (opened with the default app).
#>
[CmdletBinding(SupportsShouldProcess)]
param()

$repo = Split-Path $PSScriptRoot -Parent
$dir  = Join-Path $repo 'logs'
New-Item -ItemType Directory -Path $dir -Force | Out-Null
$file = Join-Path $dir ("mouse-diagnose-{0}.txt" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))

$out = New-Object System.Collections.Generic.List[string]
function Section($title) { $out.Add(''); $out.Add("===== $title =====") }
function Add($obj) { $out.Add(($obj | Out-String -Width 250).TrimEnd()) }

Section 'System'
Add (Get-CimInstance Win32_ComputerSystem | Select-Object Manufacturer, Model, @{n='RAM_GB';e={[math]::Round($_.TotalPhysicalMemory/1GB,1)}})
Add (Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, @{n='RAM_free_GB';e={[math]::Round($_.FreePhysicalMemory/1MB,1)}})
Add (Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, DriverDate, CurrentHorizontalResolution, CurrentRefreshRate)

Section 'Pointing devices'
Add (Get-PnpDevice -Class Mouse -ErrorAction SilentlyContinue | Select-Object Status, FriendlyName, InstanceId)
Add (Get-CimInstance Win32_PointingDevice | Select-Object Name, Manufacturer, DeviceInterface, Status)

Section 'Connection path of mouse and keyboard (device -> hub -> controller)'
# Shows whether a device hangs on a dock/hub or directly on the laptop, and on USB 2 or USB 3.
function Get-Parent($id) {
    (Get-PnpDeviceProperty -InstanceId $id -KeyName 'DEVPKEY_Device_Parent' -ErrorAction SilentlyContinue).Data
}
$inputs = @(Get-PnpDevice -PresentOnly -Class Mouse, Keyboard -ErrorAction SilentlyContinue | Where-Object InstanceId -match '^HID')
foreach ($dev in $inputs) {
    $out.Add("* $($dev.Class): $($dev.FriendlyName)")
    $id = $dev.InstanceId
    for ($i = 0; $i -lt 8 -and $id; $i++) {
        $id = Get-Parent $id
        if (-not $id) { break }
        $p = Get-PnpDevice -InstanceId $id -ErrorAction SilentlyContinue
        $out.Add(("    -> {0}  [{1}]" -f $p.FriendlyName, $id))
        if ($id -match '^(PCI|ACPI)') { break }
    }
}

Section 'Bluetooth devices'
Add (Get-PnpDevice -Class Bluetooth -ErrorAction SilentlyContinue | Where-Object Status -eq 'OK' | Select-Object FriendlyName)

Section 'Devices with problems'
Add (Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.Status -notin 'OK','Unknown' } | Select-Object Status, Class, FriendlyName, Problem)

Section 'USB controllers and hubs'
Add (Get-PnpDevice -PresentOnly -Class USB -ErrorAction SilentlyContinue | Select-Object Status, FriendlyName)

Section 'USB power saving: plan (0 = off), driver, task'
Add (powercfg /getactivescheme)
Add (powercfg /query SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 2>$null)
Add (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\USB' -ErrorAction SilentlyContinue | Select-Object DisableSelectiveSuspend)
Add (Get-ScheduledTask -TaskName 'WinCustAdp-UsbPowerSaving-Off' -ErrorAction SilentlyContinue | Select-Object TaskName, State)

Section 'Devices still allowed to switch off (should be empty)'
Add (Get-CimInstance -Namespace root\wmi -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue |
     Where-Object { $_.Enable -and $_.InstanceName -match '^(HID|USB|BTH)' } | Select-Object InstanceName)

Section 'Mouse settings'
Add (Get-ItemProperty 'HKCU:\Control Panel\Mouse' | Select-Object MouseSpeed, MouseThreshold1, MouseThreshold2, MouseSensitivity, MouseTrails)

Section 'Errors and warnings, last 3 days (USB, HID, Bluetooth, hardware, graphics)'
Add (Get-WinEvent -FilterHashtable @{ LogName = 'System'; Level = 1, 2, 3; StartTime = (Get-Date).AddDays(-3) } -ErrorAction SilentlyContinue |
     Where-Object { $_.ProviderName -match 'USB|HID|Kernel-PnP|BTH|Bluetooth|WHEA|Display|nvlddmkm|igfx|amdkmdag|dxgkrnl' } |
     Select-Object -First 40 TimeCreated, ProviderName, Id, @{n='Message';e={ ($_.Message -split "`n")[0] }})

Section 'Top CPU processes (total CPU seconds)'
Add (Get-Process | Sort-Object CPU -Descending | Select-Object -First 15 Name, Id, @{n='CPU_s';e={[math]::Round($_.CPU,0)}}, @{n='RAM_MB';e={[math]::Round($_.WorkingSet64/1MB,0)}})

Section 'Interrupt and DPC load, 5 samples (normal: below 1 %)'
Add (Get-Counter '\Processor(_Total)\% Interrupt Time', '\Processor(_Total)\% DPC Time', '\Processor(_Total)\% Processor Time' `
        -SampleInterval 1 -MaxSamples 5 -ErrorAction SilentlyContinue |
     ForEach-Object { $_.CounterSamples | Select-Object Path, @{n='Value';e={[math]::Round($_.CookedValue,2)}} })

$out | Set-Content -Path $file -Encoding UTF8
Write-Host "  Result: $file"
try { Invoke-Item -Path $file } catch { Write-Host "  (no app to open .txt - open the file by hand)" }
