@echo off
rem One click: Opera start page without ads, only your own tiles.
rem Tiles: config\opera-speeddial.json. Closes Opera, runs opera_startpage.py,
rem restarts Opera (open tabs come back). No admin rights needed.
set "OPERA=%LOCALAPPDATA%\Programs\Opera\opera.exe"

py -3 -c "import cryptography" >nul 2>&1 || py -3 -m pip install --user -q cryptography

taskkill /im opera.exe >nul 2>&1 && echo Opera wird geschlossen, offene Tabs kommen wieder.
for /l %%i in (1,1,15) do (
  tasklist /fi "imagename eq opera.exe" | find /i "opera.exe" >nul || goto closed
  timeout /t 1 /nobreak >nul
)
taskkill /f /im opera.exe >nul 2>&1
timeout /t 2 /nobreak >nul
:closed

py -3 "%~dp0opera_startpage.py" || (echo Startseite nicht umgestellt. & pause & exit /b 1)
start "" "%OPERA%"
echo Fertig. Neuer Tab zeigt jetzt nur noch deine Kacheln.
pause
