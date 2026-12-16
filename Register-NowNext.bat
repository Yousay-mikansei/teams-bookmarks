@echo off
cd /d %~dp0
echo Registering tm now / tm next in Command Palette...
powershell -ExecutionPolicy Bypass -File .\scripts\Register-NowNext.ps1 -Force
echo.
echo Done. Restart Command Palette to apply.
pause
