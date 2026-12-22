param([string]$InitialFolder = "")

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName PresentationCore
[System.Windows.Forms.Application]::EnableVisualStyles()

if (-not ([System.Management.Automation.PSTypeName]'Win32Dwm').Type) {
    Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class Win32Dwm {
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
    [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);
}
"@
}

# Program version: raise it with every change given to users (shown in the window title)
$AppVersion = "2.3.0"
$AppAuthor  = "vecolam"
$AppReleasesUrl = "https://github.com/vecolam/PhotoRatioSorter/releases"

$ScriptPath = $MyInvocation.MyCommand.Path
$ScriptName = [System.IO.Path]::GetFileName($ScriptPath)
$ScriptDir  = Split-Path -Parent $ScriptPath

# Everything except this script and the launcher lives in the "app" subfolder:
#   app\lib   - program parts loaded by this script
#   app\lang  - texts (en.json, sk.json, ...)
#   app\data  - settings, Undo history and error log (created automatically)
$AppDir       = Join-Path $ScriptDir "app"
$LibDir       = Join-Path $AppDir "lib"
$LangDir      = Join-Path $AppDir "lang"
$DataDir      = Join-Path $AppDir "data"
$ConfigPath   = Join-Path $DataDir "config.json"
$LogPath      = Join-Path $DataDir "sorting_errors.log"
$UndoPath     = Join-Path $DataDir "last_action.json"
$IconPath     = Join-Path $AppDir "PhotoRatioSorter.ico"
$LauncherPath = Join-Path $ScriptDir "PhotoRatioSorter.exe"   # starts the app without a console window (tools\build-launcher.ps1)

# Hidden folder (inside the target folder) that keeps files replaced by "Overwrite" until Undo or the next run
$BackupDirName = ".PhotoRatioSorter_overwritten"
# Every backup folder starts with this (older versions used ".PhotoRatioSorter_prepisane" - still recognized)
$BackupDirPrefix = ".PhotoRatioSorter_"

if (-not [System.IO.Directory]::Exists($DataDir)) { [void][System.IO.Directory]::CreateDirectory($DataDir) }
# One-time migration: older versions kept their files next to the script
foreach ($oldName in @("config.json", "last_action.json", "sorting_errors.log")) {
    $oldPath = Join-Path $ScriptDir $oldName
    $newPath = Join-Path $DataDir $oldName
    if ((Test-Path -LiteralPath $oldPath -PathType Leaf) -and -not (Test-Path -LiteralPath $newPath)) {
        try { Move-Item -LiteralPath $oldPath -Destination $newPath } catch {}
    }
}

$IpcStatePath = Join-Path $env:TEMP "PhotoRatioSorter_state.json"
$IpcReqPath   = Join-Path $env:TEMP "PhotoRatioSorter_req.txt"

$script:QuitApp = $false
$script:RestartRequested = $false
$RegDirKey = "HKCU:\Software\Classes\Directory\shell\PhotoRatioSorter"
$RegBgKey  = "HKCU:\Software\Classes\Directory\Background\shell\PhotoRatioSorter"

# ==============================================================================
# Program parts (app\lib\*.ps1) are loaded in order into this script's scope
# ==============================================================================
foreach ($part in @("01-language.ps1", "02-theme-and-startup.ps1", "03-rules-and-helpers.ps1", "04-dialogs.ps1", "05-main-window.ps1", "06-controls.ps1", "07-undo.ps1", "08-sorting.ps1")) {
    $partPath = Join-Path $LibDir $part
    if (-not (Test-Path -LiteralPath $partPath)) {
        [System.Windows.Forms.MessageBox]::Show("Missing program file:`r`n$partPath`r`n`r`nPlease restore the 'app' folder next to PhotoRatioSorter.ps1.", "Photo Ratio Sorter", "OK", "Error") | Out-Null
        exit 1
    }
    . $partPath
    if ($script:QuitApp) { exit }   # a part asked to quit (another window is already open, missing files)
}

try {
    Load-Config
    $ipcTimer.Start()
    [void]$form.ShowDialog()
} finally {
    try { $script:SaveDelayTimer.Stop(); $script:SaveDelayTimer.Dispose() } catch {}
    try { $scanAnimTimer.Stop(); $scanAnimTimer.Dispose() } catch {}
    if ($null -ne $script:ScanPowerShell) {
        try { $script:ScanPowerShell.Stop() } catch {}
        try { $script:ScanPowerShell.Dispose() } catch {}
    }
    try { $ipcTimer.Stop(); $ipcTimer.Dispose() } catch {}
    try { $form.Dispose() } catch {}
    try { Remove-Item -LiteralPath $IpcStatePath -Force -ErrorAction SilentlyContinue } catch {}
    try { if ($script:OwnsInstanceMutex) { $script:InstanceMutex.ReleaseMutex() }; $script:InstanceMutex.Dispose() } catch {}
    # Language change: start again (after the single-instance lock is released)
    if ($script:RestartRequested) {
        if (Test-Path -LiteralPath $LauncherPath) { Start-Process -FilePath $LauncherPath }
        else { Start-Process powershell.exe -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$ScriptPath`"" }
    }
}
