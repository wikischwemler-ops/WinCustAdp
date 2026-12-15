@echo off
rem Uninstalls all Avira products so Microsoft Defender is the only antivirus.
rem Double-click; asks for administrator rights.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0_Run.ps1" -Script "%~dp0Avira-Remove.ps1" %*
