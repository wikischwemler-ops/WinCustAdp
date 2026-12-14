@echo off
rem Everything on maximum performance on mains power: Ultimate Performance plan, CPU 100 percent,
rem no sleep, USB and all devices never powered down. Backs up the current plan first.
rem Double-click; asks for administrator rights.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0_Run.ps1" -Script "%~dp0..\scripts\Power-MaxPerformance.ps1" %*
