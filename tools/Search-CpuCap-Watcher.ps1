<#
    Watcher for the Windows Search CPU cap (installed by scripts\Search-CpuLimit.ps1).
    Runs as SYSTEM at startup. Puts SearchIndexer, SearchProtocolHost and
    SearchFilterHost into ONE job object with a hard CPU cap (total of all
    three together, share of the whole CPU). New processes are picked up every 5 s.
#>
param([ValidateRange(1, 100)][int]$MaxCpuPercent = 5)

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class JobCap {
    [StructLayout(LayoutKind.Sequential)] struct CpuRate { public uint Flags; public uint Rate; }
    [DllImport("kernel32.dll", SetLastError=true)] static extern IntPtr CreateJobObject(IntPtr a, string n);
    [DllImport("kernel32.dll", SetLastError=true)] static extern bool SetInformationJobObject(IntPtr j, int c, ref CpuRate i, int l);
    [DllImport("kernel32.dll", SetLastError=true)] static extern IntPtr OpenProcess(uint a, bool i, int pid);
    [DllImport("kernel32.dll", SetLastError=true)] static extern bool AssignProcessToJobObject(IntPtr j, IntPtr p);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    static IntPtr job = IntPtr.Zero;
    public static void Init(int percent) {
        job = CreateJobObject(IntPtr.Zero, null);
        var r = new CpuRate { Flags = 1 | 4, Rate = (uint)(percent * 100) }; // ENABLE | HARD_CAP
        if (!SetInformationJobObject(job, 15, ref r, Marshal.SizeOf(r))) throw new System.ComponentModel.Win32Exception();
    }
    public static bool Add(int pid) {
        IntPtr h = OpenProcess(0x0100 | 0x0001, false, pid); // SET_QUOTA | TERMINATE
        if (h == IntPtr.Zero) return false;
        bool ok = AssignProcessToJobObject(job, h);
        CloseHandle(h);
        return ok;
    }
}
'@

[JobCap]::Init($MaxCpuPercent)
$done = @{}
while ($true) {
    foreach ($p in Get-Process -Name SearchIndexer, SearchProtocolHost, SearchFilterHost -ErrorAction SilentlyContinue) {
        $key = "$($p.Id)-$($p.StartTime.Ticks)"
        if (-not $done.ContainsKey($key)) { $done[$key] = [JobCap]::Add($p.Id) }
    }
    if ($done.Count -gt 500) { $done.Clear() }
    Start-Sleep -Seconds 5
}
