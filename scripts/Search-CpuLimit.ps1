<#
    Limits the CPU use of Windows Search (SearchIndexer.exe, SearchProtocolHost.exe,
    SearchFilterHost.exe):

    1. HARD cap: the three processes share one job object with a hard CPU cap of
       5 % (whole CPU). Done by a startup task "WinCustAdp-SearchCpuCap" (SYSTEM)
       running C:\ProgramData\WinCustAdp\Search-CpuCap-Watcher.ps1. It also
       caps the processes that are running right now.
    2. Priority only (no cap): registry Image File Execution Options set CPU
       priority to idle and I/O priority to very low whenever these programs start.

    The search index just takes longer to build. Real file search still works.

    Undo: Unregister-ScheduledTask WinCustAdp-SearchCpuCap -Confirm:$false, and delete the keys
    HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\<exe>\PerfOptions
    (SearchIndexer.exe, SearchProtocolHost.exe, SearchFilterHost.exe); restart the PC.

    Runs automatically in Customize.cmd (elevated); single use: manual\<name>.cmd.
    Standalone: .\scripts\Search-CpuLimit.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateRange(1, 100)][int]$MaxCpuPercent = 5
)

$ErrorActionPreference = 'Stop'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Search-CpuLimit.ps1 needs administrator rights.'
}

$exes = 'SearchIndexer.exe', 'SearchProtocolHost.exe', 'SearchFilterHost.exe'
$ifeo = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'

if ($PSCmdlet.ShouldProcess('Windows Search', 'Idle CPU priority + very low I/O priority')) {
    foreach ($exe in $exes) {
        $key = "$ifeo\$exe\PerfOptions"
        New-Item -Path $key -Force | Out-Null
        Set-ItemProperty -Path $key -Name CpuPriorityClass -Type DWord -Value 1   # idle
        Set-ItemProperty -Path $key -Name IoPriority       -Type DWord -Value 0   # very low
    }
    Write-Host '  Priority: idle CPU, very low I/O (Search*.exe)'
}

if ($PSCmdlet.ShouldProcess('Windows Search', "Hard CPU cap $MaxCpuPercent % via startup task")) {
    $dir = Join-Path $env:ProgramData 'WinCustAdp'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $watcher = Join-Path $dir 'Search-CpuCap-Watcher.ps1'
    Copy-Item (Join-Path $PSScriptRoot '..\tools\Search-CpuCap-Watcher.ps1') $watcher -Force

    $name      = 'WinCustAdp-SearchCpuCap'
    $action    = New-ScheduledTaskAction -Execute 'powershell.exe' `
                    -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$watcher`" -MaxCpuPercent $MaxCpuPercent"
    $trigger   = New-ScheduledTaskTrigger -AtStartup
    $taskPrin  = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
    $settings  = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -StartWhenAvailable `
                    -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1)
    Unregister-ScheduledTask -TaskName $name -Confirm:$false -ErrorAction SilentlyContinue
    Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Principal $taskPrin -Settings $settings | Out-Null
    Start-ScheduledTask -TaskName $name
    Write-Host "  Hard cap $MaxCpuPercent % active (task $name)"
}
