@echo off
cd /d %~dp0

if not exist bookmarks.csv (
    echo bookmarks.csv not found.
    echo Put bookmarks.csv in this folder and run again.
    pause
    exit /b 1
)

echo === Preview (nothing written yet) ===
powershell -ExecutionPolicy Bypass -File .\scripts\Import-TeamsBookmarks.ps1 -CsvPath .\bookmarks.csv -DryRun
if errorlevel 1 (
    echo.
    echo Error during preview. See the message above.
    pause
    exit /b 1
)

echo.
set /p ANS=Register these bookmarks? [y/N] 
if /i not "%ANS%"=="y" (
    echo Cancelled.
    pause
    exit /b 0
)

echo.
echo === Registering ===
powershell -ExecutionPolicy Bypass -File .\scripts\Import-TeamsBookmarks.ps1 -CsvPath .\bookmarks.csv
echo.
pause
