<#
    Sets the desktop background to assets\Elektronik-Wallpaper.png (style Fill).
    The picture is copied to %USERPROFILE%\Pictures first, so the background does not depend on
    where this repo lies. Safe to run again: copies and sets only what differs.
    Registry: HKCU\Control Panel\Desktop (WallPaper, WallpaperStyle=10 Fill, TileWallpaper=0),
    applied at once with SystemParametersInfo.
    Undo: set another background in Windows (Settings > Personalization > Background).
    Standalone: .\scripts\Wallpaper.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'

$src = Join-Path $PSScriptRoot '..\assets\Elektronik-Wallpaper.png'
if (-not (Test-Path $src)) { throw "Picture missing: $src" }
$dstDir = [Environment]::GetFolderPath('MyPictures')
$dst = Join-Path $dstDir 'Elektronik-Wallpaper.png'

if ((-not (Test-Path $dst)) -or (Get-FileHash $src).Hash -ne (Get-FileHash $dst).Hash) {
    if ($PSCmdlet.ShouldProcess($dst, 'Copy picture')) {
        New-Item -ItemType Directory -Force -Path $dstDir | Out-Null
        Copy-Item $src $dst -Force
        Write-Host "  Picture copied to $dst"
    }
}

$key = 'HKCU:\Control Panel\Desktop'
$cur = Get-ItemProperty $key
if ($cur.WallPaper -eq $dst -and $cur.WallpaperStyle -eq '10' -and $cur.TileWallpaper -eq '0') {
    Write-Host '  Background already set.'
    return
}
if ($PSCmdlet.ShouldProcess($dst, 'Set desktop background (Fill)')) {
    Set-ItemProperty $key -Name WallpaperStyle -Value '10'
    Set-ItemProperty $key -Name TileWallpaper -Value '0'
    Set-ItemProperty $key -Name WallPaper -Value $dst
    Add-Type -Namespace Win32 -Name Wall -MemberDefinition '[DllImport("user32.dll", CharSet = CharSet.Auto)] public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);'
    # SPI_SETDESKWALLPAPER = 0x14, flags: update user profile + broadcast change
    if ([Win32.Wall]::SystemParametersInfo(0x14, 0, $dst, 3) -eq 0) { throw 'SystemParametersInfo failed' }
    Write-Host "  Desktop background set: $dst"
}