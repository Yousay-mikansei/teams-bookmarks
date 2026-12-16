@echo off
cd /d %~dp0
start /min powershell -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0scripts\BookmarkManagerGui.ps1"
