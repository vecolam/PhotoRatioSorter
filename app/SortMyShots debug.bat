@echo off
rem Test start with a visible console (shows PowerShell errors). Normal start: SortMyShots.exe
rem Works from any current folder, but this file must stay in the "app" folder (it starts ..\SortMyShots.ps1).
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0..\SortMyShots.ps1" %*
pause
