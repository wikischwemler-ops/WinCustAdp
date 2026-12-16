@echo off
rem Startet D-Link (DIR-2660) und danach Speedport Pro per Netzwerk neu und wartet, bis das
rem Internet wieder da ist. Doppelklick genuegt; keine Administratorrechte noetig.
rem
rem   Router-Neustart.bat              fragt kurz nach und startet beide Router neu
rem   Router-Neustart.bat -Pruefen     Trockenlauf: nur Anmeldung testen, nichts neu starten
rem   Router-Neustart.bat -Ja          ohne Rueckfrage
rem   Router-Neustart.bat -Zugang      Passwoerter neu eingeben
rem   Router-Neustart.bat -NurDLink    (oder -NurSpeedport) nur einen der beiden
rem
rem Beim ersten Lauf werden die beiden Router-Passwoerter abgefragt und verschluesselt unter
rem %LOCALAPPDATA%\WinCustAdp\router-zugang.json gespeichert (nicht im Repository).
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Router-Neustart.ps1" %*
set "RC=%ERRORLEVEL%"
echo.
pause
exit /b %RC%
