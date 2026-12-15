@echo off
rem Caps Windows Search (indexer, protocol host) at 5 percent CPU: hard cap plus idle priority.
rem Double-click; asks for administrator rights.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0_Run.ps1" -Script "%~dp0..\scripts\Search-CpuLimit.ps1" %*
