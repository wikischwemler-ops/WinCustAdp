@echo off
rem Switches off USB, mouse, keyboard and Bluetooth power saving permanently (mains and battery), re-applied at every boot.
rem Double-click; asks for administrator rights.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0_Run.ps1" -Script "%~dp0..\scripts\Usb-PowerSaving-Off.ps1" %*
