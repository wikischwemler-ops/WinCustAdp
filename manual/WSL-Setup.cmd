@echo off
rem One click: installs WSL 2 with Ubuntu on D:\WSL\Ubuntu (asks for admin rights itself).
rem Safe to run again: every phase checks first whether it is already done.
rem Options are passed through, e.g.: WSL-Setup.cmd -SpeicherGB 8 -Prozessoren 4
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0WSL-Setup.ps1" %*
pause
