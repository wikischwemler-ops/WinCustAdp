@echo off
rem Repo -> Opera: pulls the latest config\opera-*.json (if the branch has an upstream) and
rem merges Speed Dial tiles, bookmarks bar and start page settings into THIS PC's Opera.
rem Only adds what is missing, deletes nothing. "Opera-Sync-Import.cmd replace" makes the
rem Speed Dial exactly the config list (order as listed, own extra tiles behind them).
rem Opera must be closed; it asks first. Needs Python with "cryptography" (installed on demand).
cd /d "%~dp0.."
set "OPERA=%LOCALAPPDATA%\Programs\Opera\opera.exe"
py -3 -c "import cryptography" >nul 2>&1 || py -3 -m pip install --user -q cryptography

git pull --ff-only 2>nul && echo Repo aktualisiert. || echo Repo nicht aktualisiert, nehme den lokalen Stand.

tasklist /fi "imagename eq opera.exe" | find /i "opera.exe" >nul && (
  choice /m "Opera laeuft und muss fuer den Import geschlossen werden. Jetzt schliessen (Tabs kommen wieder)"
  if errorlevel 2 (echo Abgebrochen, nichts geaendert. & pause & exit /b 1)
  taskkill /im opera.exe >nul 2>&1
  for /l %%i in (1,1,20) do (
    tasklist /fi "imagename eq opera.exe" | find /i "opera.exe" >nul || goto closed
    timeout /t 1 /nobreak >nul
  )
  echo Opera schliesst sich nicht. Bitte von Hand schliessen und erneut starten. & pause & exit /b 1
)
:closed
if /i "%~1"=="replace" (set "ARGS=--replace") else set "ARGS="
py -3 "%~dp0opera_sync.py" import %ARGS% || (echo Import fehlgeschlagen. & pause & exit /b 1)
choice /m "Opera jetzt starten"
if errorlevel 1 if not errorlevel 2 start "" "%OPERA%"
pause
