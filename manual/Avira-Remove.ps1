<#
    Uninstalls all Avira products (Security, System Speedup, Phantom VPN,
    Fallback Updater) so that Microsoft Defender is the only antivirus.
    Afterwards it checks that Defender real-time protection is on.

    Undo: install Avira again from https://www.avira.com

    Manual script: not run by Customize.cmd. Start it with Avira-Remove.cmd
    (double-click, asks for admin rights). A restart afterwards is recommended.
    Preview: .\manual\Avira-Remove.ps1 -WhatIf (as admin)
#>
[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Avira-Remove.ps1 needs administrator rights.'
}

function Get-AviraEntries {
    Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
                     'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -match 'Avira' -or $_.Publisher -match 'Avira' }
}

# Silent uninstallers first, bootstrapper / generic entries last.
$entries = @(Get-AviraEntries | Sort-Object { [bool]$_.QuietUninstallString } -Descending)
if ($entries.Count -eq 0) { Write-Host '  No Avira product installed.' }

foreach ($e in $entries) {
    $cmd = if ($e.QuietUninstallString) { $e.QuietUninstallString } else { $e.UninstallString }
    if (-not $cmd) { continue }
    if (-not $PSCmdlet.ShouldProcess($e.DisplayName, 'Uninstall')) { continue }
    Write-Host "  Uninstalling $($e.DisplayName) ..."
    # Stop Avira processes/services so the uninstaller is not blocked.
    Get-Service -Name 'Avira*' -ErrorAction SilentlyContinue | Where-Object Status -eq 'Running' |
        ForEach-Object { Stop-Service $_ -Force -ErrorAction SilentlyContinue }
    $p = Start-Process -FilePath cmd.exe -ArgumentList '/c', "`"$cmd`"" -Wait -PassThru -WindowStyle Hidden
    Write-Host "    exit code $($p.ExitCode)"
}

$left = @(Get-AviraEntries)
if ($left.Count) { Write-Host "  Still listed: $($left.DisplayName -join ', ') (restart, then run again)" -ForegroundColor Yellow }

# Defender must take over again.
Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction SilentlyContinue
$s = Get-MpComputerStatus
Write-Host ("  Defender: mode {0}, real-time protection {1}" -f $s.AMRunningMode, $s.RealTimeProtectionEnabled)
