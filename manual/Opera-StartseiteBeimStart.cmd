@echo off
rem One click: Opera opens your own start page (opera-startseite) on every start.
rem No admin rights needed. Undo: Opera-StartseiteBeimStart.cmd -Undo
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Opera-StartseiteBeimStart.ps1" %*
pause
