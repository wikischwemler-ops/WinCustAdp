@echo off
rem Opera -> repo: reads Speed Dial tiles, bookmarks bar and a few start page settings from
rem THIS PC's Opera (Opera may stay open) into config\opera-*.json, shows the changes and
rem asks before committing and pushing them to the current branch (never main).
rem Needs Python with "cryptography" (installed on demand). No admin rights needed.
cd /d "%~dp0.."
py -3 -c "import cryptography" >nul 2>&1 || py -3 -m pip install --user -q cryptography

for /f "delims=" %%b in ('git rev-parse --abbrev-ref HEAD') do set "BRANCH=%%b"
if /i "%BRANCH%"=="main" (echo Auf main wird nicht gepusht. Bitte erst einen Branch anlegen, z. B. feat/opera-sync. & pause & exit /b 1)

py -3 "%~dp0opera_sync.py" export || (echo Export fehlgeschlagen. & pause & exit /b 1)
echo.
git --no-pager diff --stat -- config
git status --short -- config
echo.
choice /m "Aenderungen auf Branch %BRANCH% committen und pushen"
if errorlevel 2 (echo Nicht committet. Die Dateien in config\ sind geschrieben. & pause & exit /b 0)
git add config\opera-speeddial.json config\opera-bookmarks.json config\opera-prefs.json
git commit -m "Opera: Kacheln, Lesezeichen und Startseiten-Einstellungen von %COMPUTERNAME%"
git push -u origin %BRANCH%
pause
