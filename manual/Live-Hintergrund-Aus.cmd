@echo off
rem Stops the animated background and restores the normal wallpaper.
rem Current user only, no administrator rights needed.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\live-hintergrund\Stop-Live.ps1"
pause
