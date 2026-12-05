@echo off
rem One click: Start menu shows only a plain app list (no category tiles,
rem no "Recently added", no recommendations). Current user only, no admin needed.
reg import "%~dp0..\registry\Start-AppList-Clean.reg" || (echo Import fehlgeschlagen. & pause & exit /b 1)
taskkill /f /im StartMenuExperienceHost.exe >nul 2>&1
echo Startmenue umgestellt: nur noch die App-Liste. Oeffne Start zum Pruefen.
pause
