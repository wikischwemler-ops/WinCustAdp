@echo off
rem Opera schlank machen: Erweiterungen aus, Zusatzdienste aus, Caches loeschen, Profildateien vorher gesichert.
rem Alles reversibel: OperaCleanUp.bat -Undo   (Nur anzeigen: OperaCleanUp.bat -WhatIf)
rem Braucht nur Windows + PowerShell, keine Admin-Rechte. Fenster bleibt offen.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0OperaCleanUp.ps1" %*
