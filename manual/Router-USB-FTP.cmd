@echo off
rem One click: USB sticks on the D-Link router (FTP) as a network location in Explorer.
rem No admin rights needed. Optional: Router-USB-FTP.cmd -User Admin
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Router-USB-FTP.ps1" %*
pause
