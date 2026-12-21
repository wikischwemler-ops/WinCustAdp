<#
    Dock and USB tree check - reads only, changes nothing.

    1. Complete USB tree from every host controller: each hub/device with
       VID:PID:REV (REV = firmware revision), driver, status and problem code
    2. Every device with a problem in detail (problem code, location, parent)
    3. Thunderbolt / dock devices (controller, dock, Ethernet, audio in the dock)
    4. When devices last disappeared and came back (replugs, dock resets)
    5. USB, hub, Thunderbolt and PnP errors of the last 7 days

    Elevated: manual\Dock-Check.cmd
    Result: logs\dock-check-<timestamp>.txt (opened with the default app).
#>
[CmdletBinding(SupportsShouldProcess)]
param()

$repo = Split-Path $PSScriptRoot -Parent
$dir  = Join-Path $repo 'logs'
New-Item -ItemType Directory -Path $dir -Force | Out-Null
$file = Join-Path $dir ("dock-check-{0}.txt" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))

$out = New-Object System.Collections.Generic.List[string]
function Section($title) { $out.Add(''); $out.Add("===== $title =====") }
function Add($obj) { $out.Add(($obj | Out-String -Width 250).TrimEnd()) }
function Line($text) { $out.Add($text) }
function Prop($id, $key) { (Get-PnpDeviceProperty -InstanceId $id -KeyName $key -ErrorAction SilentlyContinue).Data }

$vendors = @{
    '03F0' = 'HP'; '0451' = 'Texas Instruments (hub, often in monitors)'; '1D5C' = 'Fresco Logic (hub, often in docks)'
    '046D' = 'Logitech'; '046A' = 'Cherry'; '8087' = 'Intel'; '0BDA' = 'Realtek'; '2109' = 'VIA Labs'; '05E3' = 'Genesys'
    '17E9' = 'DisplayLink'; '413C' = 'Dell'; '0424' = 'Microchip/SMSC'; '1997' = 'Shenzhen Riitek'; '04E8' = 'Samsung'; '18D1' = 'Google'
}
function Describe($id) {
    $hw = @(Prop $id 'DEVPKEY_Device_HardwareIds')
    $v = ''
    if ($hw -and $hw[0] -match 'VID_([0-9A-F]{4})&PID_([0-9A-F]{4})(?:&REV_([0-9A-F]{4}))?') {
        $vn = $vendors[$Matches[1]]
        $v = "{0}:{1}{2}{3}" -f $Matches[1], $Matches[2], $(if ($Matches[3]) { " rev $($Matches[3])" }), $(if ($vn) { " [$vn]" })
    }
    $v
}

# --- 1. USB tree --------------------------------------------------------------
Section '1. USB tree (from each host controller; ! = problem)'
$seen = New-Object System.Collections.Generic.HashSet[string]
function Walk($id, $depth) {
    if ($depth -gt 12 -or -not $seen.Add($id)) { return }
    $d = Get-PnpDevice -InstanceId $id -ErrorAction SilentlyContinue
    if (-not $d) { return }
    $prob = Prop $id 'DEVPKEY_Device_ProblemCode'
    $mark = if ($d.Status -ne 'OK') { "! $($d.Status) problem $prob" } else { '' }
    Line ("{0}{1}  {2}  [{3}] {4}" -f ('   ' * $depth), $d.FriendlyName, (Describe $id), (Prop $id 'DEVPKEY_Device_Service'), $mark)
    foreach ($c in @(Prop $id 'DEVPKEY_Device_Children')) { if ($c) { Walk $c ($depth + 1) } }
}
$controllers = @(Get-PnpDevice -PresentOnly -Class USB -ErrorAction SilentlyContinue | Where-Object FriendlyName -match 'Host Controller')
foreach ($c in $controllers) { Line ''; Walk $c.InstanceId 0 }

# --- 2. Problem devices ------------------------------------------------------
Section '2. Devices with a problem (USB, hubs, dock)'
foreach ($d in @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Error' })) {
    $id = $d.InstanceId
    Line ''
    Line ("{0}  [{1}]" -f $d.FriendlyName, $id)
    Line ("    class {0}, problem code {1}, status {2}" -f $d.Class, (Prop $id 'DEVPKEY_Device_ProblemCode'), (Prop $id 'DEVPKEY_Device_ProblemStatus'))
    Line ("    ids     : {0}" -f (Describe $id))
    Line ("    location: {0}" -f ((@(Prop $id 'DEVPKEY_Device_LocationPaths')) -join ' | '))
    $p = Prop $id 'DEVPKEY_Device_Parent'
    if ($p) { Line ("    parent  : {0}  {1}" -f (Get-PnpDevice -InstanceId $p -ErrorAction SilentlyContinue).FriendlyName, (Describe $p)) }
}
Line ''
Line 'Problem code 10 = device cannot start, 22 = disabled, 28 = no driver, 43 = device reported a failure.'

# --- 3. Thunderbolt / dock ---------------------------------------------------
Section '3. Thunderbolt and dock devices'
Add (Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
     Where-Object { $_.FriendlyName -match 'Thunderbolt|Dock|USB4|I225|2\.5G|Display Audio|Billboard' -or $_.InstanceId -match 'VID_03F0|TBT|USB4' } |
     Select-Object Status, Class, FriendlyName | Sort-Object Class, FriendlyName | Format-Table -AutoSize)
Add (Get-NetAdapter -ErrorAction SilentlyContinue | Select-Object Name, InterfaceDescription, Status, LinkSpeed | Format-Table -AutoSize)

# --- 4. Last removal / arrival ------------------------------------------------
Section '4. Last removal and arrival of hubs, receivers and keyboards (replugs, dock resets)'
$rows = foreach ($d in @(Get-PnpDevice -PresentOnly -Class USB, HIDClass, Mouse, Keyboard -ErrorAction SilentlyContinue)) {
    $rem = Prop $d.InstanceId 'DEVPKEY_Device_LastRemovalDate'
    $arr = Prop $d.InstanceId 'DEVPKEY_Device_LastArrivalDate'
    if (-not $rem -and -not $arr) { continue }
    [pscustomobject]@{ LastArrival = $arr; LastRemoval = $rem; Device = $d.FriendlyName; Ids = (Describe $d.InstanceId) }
}
Add ($rows | Sort-Object LastArrival -Descending | Select-Object -First 40 | Format-Table -AutoSize)

# --- 5. Errors ---------------------------------------------------------------
Section '5. Errors and warnings, last 7 days (USB, hub, Thunderbolt, PnP)'
Add (Get-WinEvent -FilterHashtable @{ LogName = 'System'; Level = 1, 2, 3; StartTime = (Get-Date).AddDays(-7) } -ErrorAction SilentlyContinue |
     Where-Object { $_.ProviderName -match 'USB|Kernel-PnP|Thunderbolt|TbtBus|nhi|UCM|UcmUcsi|ACPI' } |
     Select-Object -First 60 TimeCreated, ProviderName, Id, @{n='Message';e={ ($_.Message -split "`n")[0] }} | Format-Table -AutoSize -Wrap)

$out | Set-Content -Path $file -Encoding UTF8
Write-Host "  Result: $file"
try { Invoke-Item -Path $file } catch { Write-Host "  (no app to open .txt - open the file by hand)" }
