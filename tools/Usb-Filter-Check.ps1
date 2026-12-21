<#
    Shows every driver that sits between the mouse/keyboard and Windows - reads only.

    1. Class filters (apply to every device of a class): UpperFilters/LowerFilters of
       Mouse, Keyboard, HIDClass, USB, USBDevice
    2. Full driver stack of every present mouse/keyboard, walked up to the USB host
       controller: per device the function driver (Service) and its device-level
       Upper/LowerFilters
    3. Every filter driver found: file, version, company, signer, start type, state
    4. All running non-Microsoft kernel drivers (anything that could hook USB/HID)
    5. Known USB/HID capture and redirection drivers (USBPcap, VirtualBox, VMware,
       usbipd, HidHide, Interception, ViGEm, remote-USB tools ...) and their state

    Elevated: manual\Usb-Filter-Check.cmd
    Result: logs\usb-filter-check-<timestamp>.txt (opened with the default app).
#>
[CmdletBinding(SupportsShouldProcess)]
param()

$repo = Split-Path $PSScriptRoot -Parent
$dir  = Join-Path $repo 'logs'
New-Item -ItemType Directory -Path $dir -Force | Out-Null
$file = Join-Path $dir ("usb-filter-check-{0}.txt" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))

$out = New-Object System.Collections.Generic.List[string]
function Section($title) { $out.Add(''); $out.Add("===== $title =====") }
function Add($obj) { $out.Add(($obj | Out-String -Width 250).TrimEnd()) }
function Line($text) { $out.Add($text) }

$allFilters = New-Object System.Collections.Generic.HashSet[string]([StringComparer]::OrdinalIgnoreCase)

function Get-Prop($id, $key) {
    (Get-PnpDeviceProperty -InstanceId $id -KeyName $key -ErrorAction SilentlyContinue).Data
}

# --- 1. Class filters -------------------------------------------------------
Section '1. Class filters (UpperFilters / LowerFilters for the whole device class)'
$classes = [ordered]@{
    'Mouse'     = '{4d36e96f-e325-11ce-bfc1-08002be10318}'
    'Keyboard'  = '{4d36e96b-e325-11ce-bfc1-08002be10318}'
    'HIDClass'  = '{745a17a0-74d3-11d0-b6fe-00a0c90f57da}'
    'USB'       = '{36fc9e60-c465-11cf-8056-444553540000}'
    'USBDevice' = '{88bae032-5a81-49f0-bc3d-a4ff138216d6}'
}
foreach ($name in $classes.Keys) {
    $key = "HKLM:\SYSTEM\CurrentControlSet\Control\Class\$($classes[$name])"
    $p = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
    $up = @($p.UpperFilters) -ne $null; $lo = @($p.LowerFilters) -ne $null
    Line ("{0,-10} Upper: {1,-40} Lower: {2}" -f $name, ($up -join ', '), ($lo -join ', '))
    $up + $lo | Where-Object { $_ } | ForEach-Object { [void]$allFilters.Add($_) }
}
Line ''
Line 'Windows default: Mouse Upper = mouclass, Keyboard Upper = kbdclass, the others normally empty.'

# --- 2. Driver stack per input device ----------------------------------------
Section '2. Driver stack of every mouse and keyboard (device -> ... -> USB host controller)'
$inputs = @(Get-PnpDevice -PresentOnly -Class Mouse, Keyboard -ErrorAction SilentlyContinue)
foreach ($dev in $inputs) {
    Line ''
    Line "### $($dev.Class): $($dev.FriendlyName)  [$($dev.InstanceId)]"
    $id = $dev.InstanceId
    for ($i = 0; $i -lt 10 -and $id; $i++) {
        $d   = Get-PnpDevice -InstanceId $id -ErrorAction SilentlyContinue
        $svc = Get-Prop $id 'DEVPKEY_Device_Service'
        $up  = @(Get-Prop $id 'DEVPKEY_Device_UpperFilters')
        $lo  = @(Get-Prop $id 'DEVPKEY_Device_LowerFilters')
        $drv = Get-Prop $id 'DEVPKEY_Device_DriverProvider'
        $up + $lo | Where-Object { $_ } | ForEach-Object { [void]$allFilters.Add($_) }
        $flt = @()
        if ($up -and $up[0]) { $flt += "UPPER FILTER: $($up -join ', ')" }
        if ($lo -and $lo[0]) { $flt += "LOWER FILTER: $($lo -join ', ')" }
        Line ("  {0}{1}  | driver: {2} ({3})  {4}" -f ('  ' * $i), $d.FriendlyName, $svc, $drv, ($flt -join '  '))
        if ($id -match '^(PCI|ACPI)\\') { break }
        $id = Get-Prop $id 'DEVPKEY_Device_Parent'
    }
}

# --- 3. Details of every filter driver ---------------------------------------
Section '3. Filter drivers found above - file, company, signer, state'
$default = 'mouclass', 'kbdclass'
foreach ($f in $allFilters) {
    $svc = Get-CimInstance Win32_SystemDriver -Filter "Name='$f'" -ErrorAction SilentlyContinue
    $path = if ($svc) { $svc.PathName -replace '^\\\?\?\\', '' -replace '^\\SystemRoot', $env:SystemRoot -replace '^System32', "$env:SystemRoot\System32" } else { $null }
    $info = if ($path -and (Test-Path $path)) { Get-Item $path } else { $null }
    $sig  = if ($info) { Get-AuthenticodeSignature $info.FullName } else { $null }
    $mark = if ($default -contains $f) { '(Windows default)' } else { '<-- check' }
    Line ("{0,-18} {1}" -f $f, $mark)
    Line ("    state: {0}, start: {1}" -f $svc.State, $svc.StartMode)
    Line ("    file : {0}" -f $path)
    if ($info) {
        Line ("    company: {0} | product: {1} | version: {2}" -f $info.VersionInfo.CompanyName, $info.VersionInfo.ProductName, $info.VersionInfo.FileVersion)
        Line ("    signer : {0}" -f ($sig.SignerCertificate.Subject -replace ',.*$', ''))
    }
}

# --- 4. Running third-party kernel drivers -----------------------------------
Section '4. Running kernel drivers NOT from Microsoft'
$rows = foreach ($s in @(Get-CimInstance Win32_SystemDriver -Filter "State='Running'" -ErrorAction SilentlyContinue)) {
    $path = $s.PathName -replace '^\\\?\?\\', '' -replace '^\\SystemRoot', $env:SystemRoot -replace '^System32', "$env:SystemRoot\System32"
    if (-not $path -or -not (Test-Path $path)) { continue }
    $vi = (Get-Item $path).VersionInfo
    if ($vi.CompanyName -match 'Microsoft') { continue }
    [pscustomobject]@{ Name = $s.Name; Company = $vi.CompanyName; Product = $vi.ProductName; Version = $vi.FileVersion; File = Split-Path $path -Leaf }
}
Add ($rows | Sort-Object Company, Name)

# --- 5. Known USB/HID capture and redirection drivers ------------------------
Section '5. Known USB/HID capture, filter and redirection drivers'
$known = [ordered]@{
    'USBPcap'      = 'Wireshark USB capture - filter on every USB root hub'
    'VBoxUSBMon'   = 'VirtualBox USB filter'
    'VBoxUSB'      = 'VirtualBox USB'
    'hcmon'        = 'VMware USB monitor'
    'vmusb'        = 'VMware USB'
    'VMUSBArbService' = 'VMware USB arbitration'
    'usbipd'       = 'usbipd-win (USB to WSL)'
    'VBoxUsbIpd'   = 'usbipd stub'
    'HidHide'      = 'HidHide - hides/filters HID devices'
    'keyboard'     = 'Interception keyboard filter'
    'mouse'        = 'Interception mouse filter'
    'ViGEmBus'     = 'virtual gamepad bus'
    'vusbbus'      = 'remote USB bus'
    'NetUSBService'= 'network USB redirect'
    'FTUSBHub'     = 'FabulaTech USB redirect'
    'evuh'         = 'Eltima/USB Network Gate'
    'vhusb3hc'     = 'VirtualHere'
    'DLIDUSB'      = 'DisplayLink USB'
    'dlkmd'        = 'DisplayLink'
    'parsecvusba'  = 'Parsec virtual USB'
    'RzDev'        = 'Razer device filter'
    'LGJoyXlCore'  = 'Logitech gaming filter'
    'LgCoreTemp'   = 'Logitech'
    'logi_joy_bus_enum' = 'Logitech virtual bus'
}
foreach ($n in $known.Keys) {
    $s = Get-CimInstance Win32_SystemDriver -Filter "Name='$n'" -ErrorAction SilentlyContinue
    if ($s) { Line ("{0,-18} {1,-9} start {2,-8} {3}" -f $n, $s.State, $s.StartMode, $known[$n]) }
}
Line '(only installed ones are listed)'

# --- 6. User-mode programs that may hook mouse input -------------------------
# Global mouse hooks (WH_MOUSE_LL) run inside a normal program: every mouse move
# waits until that program has handled it. Windows cannot list hook owners, so
# this shows all running non-Microsoft programs plus known hook users.
Section '6. Running non-Microsoft programs (possible global mouse/keyboard hooks)'
$hookHints = 'AutoHotkey|PowerToys|Logi|LGHUB|SetPoint|Options|ShareX|Greenshot|ScreenCraft|Craft|TeamViewer|AnyDesk|RustDesk|Parsec|Synaptics|SynTP|Razer|Corsair|Steelseries|XTU|Intel|claude|Spy|Hook|Macro|Mouse|Key|Capture|Record|Overlay|Wallpaper|chrome'
$procs = foreach ($p in @(Get-Process -ErrorAction SilentlyContinue)) {
    $path = $null; try { $path = $p.MainModule.FileName } catch { }
    if (-not $path) { continue }
    $vi = (Get-Item $path -ErrorAction SilentlyContinue).VersionInfo
    if ($vi.CompanyName -match 'Microsoft' -and $path -match '\\Windows\\') { continue }
    [pscustomobject]@{
        Hint    = if (($p.ProcessName + ' ' + $vi.CompanyName + ' ' + $vi.ProductName) -match $hookHints) { '*' } else { '' }
        Name    = $p.ProcessName
        Id      = $p.Id
        CPU_s   = [math]::Round($p.CPU, 0)
        Company = $vi.CompanyName
        Path    = $path
    }
}
Add ($procs | Sort-Object @{e='Hint';Descending=$true}, Name | Format-Table -AutoSize)
Line '* = name/company typical for programs that hook mouse, keyboard or screen'

$out | Set-Content -Path $file -Encoding UTF8
Write-Host "  Result: $file"
try { Invoke-Item -Path $file } catch { Write-Host "  (no app to open .txt - open the file by hand)" }
