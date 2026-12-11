@echo off
rem Starts the app with a visible console (shows PowerShell errors). Normal start: PhotoRatioSorter.vbs
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0..\PhotoRatioSorter.ps1"
pause
