@echo off
rem Mouse lag diagnosis: reads devices, USB power saving, errors and interrupt load. Changes nothing.
rem Double-click (best while the mouse lags); asks for administrator rights. Result in logs\.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0_Run.ps1" -Script "%~dp0..\tools\Mouse-Diagnose.ps1" %*
