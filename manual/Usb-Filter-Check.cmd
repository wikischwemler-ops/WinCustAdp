@echo off
rem Lists every driver between mouse/keyboard and Windows (class and device filters, USB capture tools). Changes nothing.
rem Double-click; asks for administrator rights. Result in logs\.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0_Run.ps1" -Script "%~dp0..\tools\Usb-Filter-Check.ps1" %*
