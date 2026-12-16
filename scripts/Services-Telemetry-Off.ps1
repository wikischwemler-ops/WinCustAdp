<#
.SYNOPSIS
    Stops and disables telemetry-related background services (nothing is deleted).

.DESCRIPTION
    Only the startup type is changed, so each service can be switched back on.
    Undo (as admin), e.g.: sc config DiagTrack start= auto ; sc start DiagTrack
    Windows Defender and Windows Update services are deliberately not touched.
#>
$services = [ordered]@{
    'DiagTrack'        = 'Disabled'  # Connected User Experiences and Telemetry
    'dmwappushservice' = 'Disabled'  # WAP push routing used for telemetry
    'MapsBroker'       = 'Disabled'  # Downloaded Maps Manager
    'RetailDemo'       = 'Disabled'  # Retail demo mode
    'WerSvc'           = 'Manual'    # Windows Error Reporting
}

foreach ($name in $services.Keys) {
    $svc = Get-Service -Name $name -ErrorAction SilentlyContinue
    if (-not $svc) { Write-Host "  $name not present, skipped"; continue }
    try {
        if ($svc.Status -eq 'Running') { Stop-Service -Name $name -Force -ErrorAction Stop }
        Set-Service -Name $name -StartupType $services[$name] -ErrorAction Stop
        Write-Host "  $name -> $($services[$name])"
    } catch {
        Write-Host "  $name could not be changed: $($_.Exception.Message)" -ForegroundColor Yellow
    }
}
