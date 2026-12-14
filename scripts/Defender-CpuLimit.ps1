<#
    Limits how much CPU Microsoft Defender uses for scans:

    - average scan load at most 20 % (ScanAvgCPULoadFactor)
    - scan threads run with low priority (EnableLowCpuPriority)
    - scheduled scans only when the PC is idle (ScanOnlyIfIdleEnabled)

    Real-time protection is not affected. The values are Defender settings and
    stay until you change them.

    Undo: Set-MpPreference -ScanAvgCPULoadFactor 50 -EnableLowCpuPriority $false

    Runs automatically in Customize.cmd (elevated); single use: manual\<name>.cmd.
    Standalone: .\scripts\Defender-CpuLimit.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateRange(5, 100)][int]$MaxCpuPercent = 20
)

$ErrorActionPreference = 'Stop'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Defender-CpuLimit.ps1 needs administrator rights.'
}

if ($PSCmdlet.ShouldProcess('Microsoft Defender', "Limit scan CPU to $MaxCpuPercent %, low priority, idle only")) {
    Set-MpPreference -ScanAvgCPULoadFactor $MaxCpuPercent -EnableLowCpuPriority $true `
                     -DisableCpuThrottleOnIdleScans $false -ScanOnlyIfIdleEnabled $true
    $p = Get-MpPreference
    Write-Host ("  Scan CPU max {0} %, low priority {1}, idle only {2}" -f $p.ScanAvgCPULoadFactor, $p.EnableLowCpuPriority, $p.ScanOnlyIfIdleEnabled)
}
