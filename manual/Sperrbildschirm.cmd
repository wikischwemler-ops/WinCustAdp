@echo off
rem Sets live-hintergrund\hintergrund.png as lock screen picture.
rem Current user only, no administrator rights needed.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\live-hintergrund\Set-LockScreen.ps1"
pause
