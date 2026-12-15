@echo off
rem Starts the animated desktop background behind the icons (needs Chrome).
rem Current user only, no administrator rights needed.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0..\live-hintergrund\Start-Live.ps1"
pause
