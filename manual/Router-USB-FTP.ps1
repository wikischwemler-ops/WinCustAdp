# Adds the USB sticks on the D-Link router (FTP) as a network location in
# Explorer ("Dieser PC" -> Netzwerkadressen) and opens it.
# No admin rights needed. No password is stored here: Explorer asks for it
# on first use and can remember it ("Kennwort speichern").
# Undo: right-click the network location in "Dieser PC" -> Loeschen.
param(
    [string]$Router = '192.168.0.1',
    [string]$User   = '',
    [string]$Name   = 'Router-USB'
)
$ErrorActionPreference = 'Stop'
if (-not $User) { $User = (Read-Host 'FTP-Benutzername am Router').Trim() }
if (-not $User) { throw 'Kein Benutzername angegeben.' }
$url  = "ftp://$User@$Router/"
$root = Join-Path $env:APPDATA 'Microsoft\Windows\Network Shortcuts'
$dir  = Join-Path $root $Name

# A network location is a read-only folder with a desktop.ini (folder shortcut)
# and a target.lnk pointing to the address.
if (Test-Path $dir) { Remove-Item $dir -Recurse -Force }
$null = New-Item -ItemType Directory -Path $dir
Set-Content -Path (Join-Path $dir 'desktop.ini') -Encoding Unicode -Value @(
    '[.ShellClassInfo]'
    'CLSID2={0AFACED1-E828-11D1-9187-B532F1E9575D}'
    'Flags=2'
)
# WScript.Shell drops ftp:// targets, so build the link from the shell's own
# item ID list of the address (IShellLink.SetIDList).
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices; using System.Runtime.InteropServices.ComTypes;
public static class NetLink {
    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    static extern int SHParseDisplayName(string name, IntPtr bc, out IntPtr pidl, uint sfgao, out uint attr);
    [ComImport, Guid("00021401-0000-0000-C000-000000000046")] class ShellLink {}
    [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("000214F9-0000-0000-C000-000000000046")]
    interface IShellLinkW {
        void GetPath(IntPtr a, int b, IntPtr c, int d); void GetIDList(out IntPtr p); void SetIDList(IntPtr p);
        void GetDescription(IntPtr a, int b); void SetDescription([MarshalAs(UnmanagedType.LPWStr)] string s);
    }
    public static void Create(string target, string lnkPath, string desc) {
        IntPtr pidl; uint attr;
        int hr = SHParseDisplayName(target, IntPtr.Zero, out pidl, 0, out attr);
        if (hr != 0) Marshal.ThrowExceptionForHR(hr);
        var link = (IShellLinkW)new ShellLink();
        link.SetIDList(pidl); link.SetDescription(desc);
        ((IPersistFile)link).Save(lnkPath, true);
        Marshal.FreeCoTaskMem(pidl);
    }
}
'@
[NetLink]::Create($url, (Join-Path $dir 'target.lnk'), $url)
(Get-Item (Join-Path $dir 'desktop.ini') -Force).Attributes = 'Hidden, System'
(Get-Item $dir).Attributes = 'ReadOnly, Directory'

Write-Host "Netzwerkadresse '$Name' angelegt: $url"
Write-Host 'Zu finden im Explorer unter "Dieser PC" -> Netzwerkadressen.'
Write-Host "Beim ersten Oeffnen das Router-Kennwort fuer '$User' eingeben und 'Kennwort speichern' anhaken."
Start-Process explorer.exe $url
