@echo off
rem Dock and USB tree check: every hub with firmware revision, problem devices, Thunderbolt, replug times, errors. Changes nothing.
rem Double-click; asks for administrator rights. Result in logs\.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0_Run.ps1" -Script "%~dp0..\tools\Dock-Check.ps1" %*
