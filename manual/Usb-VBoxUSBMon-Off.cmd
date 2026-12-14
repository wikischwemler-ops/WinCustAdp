@echo off
rem Switches off the VirtualBox USB filter driver (VBoxUSBMon), which can delay USB input.
rem Double-click; asks for administrator rights. Do not use if you need USB in VirtualBox.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0_Run.ps1" -Script "%~dp0..\scripts\Usb-VBoxUSBMon-Off.ps1" %*
