param([string]$InitialFolder = "")

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName PresentationCore
[System.Windows.Forms.Application]::EnableVisualStyles()

# Program version: raise it with every change given to users (shown in the window title)
$AppVersion = "2.5.1"
$AppAuthor  = "vecolam"
$AppUserModelId = "vecolam.SortMyShots"   # identity on the taskbar, the same as in tools\installer\SortMyShots.iss
$AppReleasesUrl = "https://github.com/vecolam/SortMyShots/releases"

$ScriptPath = $MyInvocation.MyCommand.Path
$ScriptName = [System.IO.Path]::GetFileName($ScriptPath)
$ScriptDir  = Split-Path -Parent $ScriptPath

# Everything except this script and the launcher lives in the "app" subfolder:
#   app\lib   - program parts loaded by this script
#   app\lang  - texts (en.json, sk.json, ...)
#   app\fonts - fonts of the window (SIL Open Font License)
#   app\data  - settings, Undo history and error log (created automatically)
$AppDir       = Join-Path $ScriptDir "app"
$LibDir       = Join-Path $AppDir "lib"
$LangDir      = Join-Path $AppDir "lang"
$DataDir      = Join-Path $AppDir "data"
$ConfigPath   = Join-Path $DataDir "config.json"
$LogPath      = Join-Path $DataDir "sorting_errors.log"
$UndoPath     = Join-Path $DataDir "last_action.json"
$IconPath     = Join-Path $AppDir "SortMyShots.ico"
$FontDir      = Join-Path $AppDir "fonts"
$LauncherPath = Join-Path $ScriptDir "SortMyShots.exe"   # starts the app without a console window (tools\build-launcher.ps1)

# Hidden folder (inside the target folder) that keeps files replaced by "Overwrite" until Undo or the next run
$BackupDirName = ".SortMyShots_overwritten"
# Every backup folder starts with one of these (the second one is from versions before 2.5, when the app was called Photo Ratio Sorter)
$BackupDirPrefixes = @(".SortMyShots_", ".PhotoRatioSorter_")

if (-not [System.IO.Directory]::Exists($DataDir)) { [void][System.IO.Directory]::CreateDirectory($DataDir) }
# One-time migration: older versions kept their files next to the script
foreach ($oldName in @("config.json", "last_action.json", "sorting_errors.log")) {
    $oldPath = Join-Path $ScriptDir $oldName
    $newPath = Join-Path $DataDir $oldName
    if ((Test-Path -LiteralPath $oldPath -PathType Leaf) -and -not (Test-Path -LiteralPath $newPath)) {
        try { Move-Item -LiteralPath $oldPath -Destination $newPath } catch {}
    }
}

$IpcStatePath = Join-Path $env:TEMP "SortMyShots_state.json"
$IpcReqPath   = Join-Path $env:TEMP "SortMyShots_req.txt"

$script:QuitApp = $false
$script:RestartRequested = $false
$RegDirKey = "HKCU:\Software\Classes\Directory\shell\SortMyShots"
$RegBgKey  = "HKCU:\Software\Classes\Directory\Background\shell\SortMyShots"
# Right-click entries under the old name of the app; Repair-ContextMenu replaces them
$OldRegKeys = @("HKCU:\Software\Classes\Directory\shell\PhotoRatioSorter", "HKCU:\Software\Classes\Directory\Background\shell\PhotoRatioSorter")

# ==============================================================================
# Program parts (app\lib\*.ps1) are loaded in order into this script's scope
# ==============================================================================
foreach ($part in @("ui.cs", "01-language.ps1", "02-theme-and-startup.ps1", "03-rules-and-helpers.ps1", "04-dialogs.ps1", "05-main-window.ps1", "06-controls.ps1", "07-undo.ps1", "08-sorting.ps1")) {
    $partPath = Join-Path $LibDir $part
    if (-not (Test-Path -LiteralPath $partPath)) {
        [System.Windows.Forms.MessageBox]::Show("Missing program file:`r`n$partPath`r`n`r`nPlease restore the 'app' folder next to SortMyShots.ps1.", "Sort My Shots", "OK", "Error") | Out-Null
        exit 1
    }
    if ($part -eq "ui.cs") { Add-Type -TypeDefinition ([System.IO.File]::ReadAllText($partPath)) -ReferencedAssemblies System.Windows.Forms, System.Drawing; [UiTaskbar]::SetProcess($AppUserModelId); continue }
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
