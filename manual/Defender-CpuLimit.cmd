@echo off
rem Limits Defender scans to 10 percent CPU, low priority, only when idle. Real-time protection stays on.
rem Double-click; asks for administrator rights.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0_Run.ps1" -Script "%~dp0..\scripts\Defender-CpuLimit.ps1" %*
