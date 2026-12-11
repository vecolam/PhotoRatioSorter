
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

$ScriptPath = $MyInvocation.MyCommand.Path
$ScriptName = [System.IO.Path]::GetFileName($ScriptPath)
$ScriptDir  = Split-Path -Parent $ScriptPath
$LangDir    = Join-Path $ScriptDir "lang"
$ConfigPath = Join-Path $ScriptDir "config.json"
$LogPath    = Join-Path $ScriptDir "sorting_errors.log"
$UndoPath   = Join-Path $ScriptDir "last_action.json"
$IconPath   = Join-Path $ScriptDir "PhotoRatioSorter.ico"

$IpcStatePath = Join-Path $env:TEMP "PhotoRatioSorter_state.json"
$IpcReqPath   = Join-Path $env:TEMP "PhotoRatioSorter_req.txt"

$RegDirKey = "HKCU:\Software\Classes\Directory\shell\PhotoRatioSorter"
$RegBgKey  = "HKCU:\Software\Classes\Directory\Background\shell\PhotoRatioSorter"

# ==============================================================================
# Built-in Language Fallbacks (English & Slovak) + External lang\*.json Loader
# ==============================================================================
$script:BuiltinEnStrings = @{
    AlreadyRunningSortingTitle = "Process running"
    AlreadyRunningSortingMsg   = "Photo Ratio Sorter is already running (PID: {0}) and is currently sorting photos.`r`nThe running process was not interrupted."
    AlreadyRunningTitle        = "Application already running"
    AlreadyRunningMsg          = "Photo Ratio Sorter is already running in another window (PID: {0})."
    IpcLoadNewPrompt           = "The application is already open (idle).`r`nDo you want to load the new folder:`r`n{0}`r`n`r`n(Yes = load new | No = keep current window)"
    IpcAlreadyOpenSame         = "Photo Ratio Sorter is already open."
    IpcAlreadyOpenNoMulti      = "Photo Ratio Sorter is already open (multiple windows are not allowed)."

    Rule1x1Name        = "1x1 Square"
    RuleUpTo16x9Name   = "Up to 16:9"
    RulePanoramaName   = "Panorama"
    RuleAllName        = "All ratios"
    Rule1x1Folder      = "1x1_Square"
    RuleUpTo16x9Folder = "Up_to_16x9"
    RulePanoramaFolder = "Panorama"
    RuleAllFolder      = "All_photos"
    CondAllRatios      = "all ratios (no limit)"
    CondAnd            = "and"
    CondAndAlso        = "and also"
    OpNoLimit          = "no limit"
    AutoNoLimit        = "auto: no limit"
    RatioLabel         = "ratio"

    CodecNoteHEIF      = "Required for iPhone photos (.heic) and .avif"
    CodecNoteHEVC      = "Required together with HEIF for most .heic photos"
    CodecNoteWEBP      = "Required for .webp images"
    CodecNoteAV1       = "Required for .avif images"
    CodecNoteRAW       = "Required for RAW formats (CR2, CR3, NEF, ARW, DNG...)"
    CodecsDlgTitle     = "Windows Format and Codec Support"
    CodecsIntroMissing = "The folder contains photos that require an additional Windows codec. Without installation, their dimensions may not be readable (or use 'All ratios' without prefix):"
    CodecsIntroList    = "Overview of installed Windows extensions for reading modern and RAW formats:"
    CodecInstalled     = "Installed"
    CodecMissing       = "Missing"
    BtnContinueAnyway  = "Continue anyway"
    BtnCancel          = "Cancel"
    BtnClose           = "Close"

    DriveRootTitle       = "Drive Root Protection"
    DriveRootPrompt      = "Files cannot be saved directly to the drive root ({0}).`r`nEnter a name for the new subfolder to create inside it:"
    DriveRootDefaultName = "Sorted_photos"
    BtnCreateAndUse      = "Create & use"
    InvalidFolderTitle   = "Invalid name"
    InvalidFolderMsg     = "Enter a valid folder name (max. 80 characters, without \ / : * ? `" < > |)."

    SettingsTitle             = "Application Settings"
    SettingsLangLabel         = "Interface language:"
    SettingsLangAuto          = "Automatic (Windows)"
    SettingsLangRestartNote   = "Note: Restart the application to apply a language change."
    SettingsMaxGapLabel       = "Max ratio checked for gaps:"
    SettingsNoLimit           = "No limit (check up to infinity)"
    SettingsGapHint           = "Above this value (default 3, max. 100), empty range is not reported as a gap."
    SettingsTolLabel          = "Boundary tolerance (margin):"
    SettingsTolInvalid        = "Enter a valid tolerance between 0 and 0.1 (e.g. 0.005)."
    SettingsTolExample        = "Example at 1000 px long side: margin {0} ≈ ±{1} px at 16:9 (±{2} px at 4:3, ±{3} px at 1:1)"
    SettingsTolInvalidPreview = "Invalid tolerance value (enter 0 to 0.1, e.g. 0.005)"
    SettingsCodecsBtn         = "Check codecs (HEIC / WebP / RAW)..."
    BtnSave                   = "Save"
    InvalidValTitle           = "Invalid value"
    InvalidGapValMsg          = "Enter a valid value > 1 and <= 100 (e.g. 3 or 4:1)."

    AnomalyPromptTitle    = "Gap or Overlap Warning"
    AnomalyPromptIntro    = "Saving this rule would cause the following anomalies in rule definitions:`r`n"
    AnomalyOverlapLine    = "  • OVERLAP: {0}"
    AnomalyGapLine        = "  • GAP (uncovered): {0}"
    AnomalyHealProposal   = "`r`nProposed automatic fix: {0}"
    HealSplit             = "'{0}' split around {1}"
    HealSplitTwo          = "'{0}' split into 2 parts"
    HealAdjusted          = "'{0}' to {1}"
    BtnAutoAdjustNeighbor = "Auto-adjust neighbor"
    BtnEditValueSign      = "Edit value / operator"
    BtnKeepWithAnomaly    = "Save with anomaly"
    DeleteRuleTitle       = "Delete rule '{0}'"
    DeleteRulePrompt      = "Deleting rule '{0} ({1})' may create a gap in ranges.`r`nHow should the missing range be handled?"
    BtnExtendLower        = "Extend lower rule '{0}' to ({1})"
    BtnExtendHigher       = "Extend higher rule '{0}' to ({1})"
    BtnDeleteNoExtend     = "Delete without extending"

    ErrExactVal              = "Enter a valid value (1 to 100) for exact match (=)."
    ErrCond1                 = "Invalid entry in Condition 1 (e.g. 16:9 or 1.78, range 1 to 100)."
    ErrCond2                 = "Invalid entry in Condition 2 (e.g. 20:9 or 2.22, range 1 to 100)."
    ErrUpperLower            = "Upper bound ({0}) must be greater than lower bound ({1})!"
    RuleDlgEditTitle         = "Edit rule"
    RuleDlgNewTitle          = "New custom rule"
    RuleDlgDefaultName       = "Wide 16:9 - 20:9"
    RuleDlgDefaultFolder     = "Custom_folder"
    RuleNameLabel            = "Rule name:"
    RuleHint                 = "Enter ratio (e.g. 16:9, 20x10) or number (1 to 100). Empty field auto-completes:"
    RuleCond1                = "Condition 1:"
    RuleCond2                = "Condition 2:"
    RuleTargetSubfolder      = "Target subfolder:"
    BtnSaveRule              = "Save rule"
    RuleInvalidWord          = "invalid"
    RulePrevExact            = "Result: ratio = {0}  (exact match ±0.0005)"
    RulePrevAllWarn          = "WARNING: Applies to ALL photo sizes (conflicts with other filters)! When enabled, other filters are disabled and locked."
    RulePrevResult           = "Result: "
    MissingNameTitle         = "Missing name"
    MissingNameMsg           = "Enter a rule name (max. 60 characters)."
    InvalidSubfolderMsg      = "Subfolder name '{0}' is invalid (max. 80 characters, without \ / : * ? `" < > |)."
    InvalidRangeTitle        = "Invalid range"
    AllRatiosConflictTitle   = "Conflict with 'All ratios' filter"
    AllRatiosConflictMsg     = "The 'both no limit' rule applies to ALL sizes and conflicts with other active filters.`r`nTo avoid loops, no other filter can be active at the same time."
    BtnActivateDisableOthers = "Activate & disable others"
    BtnSaveDisabled          = "Save as disabled"

    RenameDlgTitle  = "Rename folder"
    RenameDlgPrompt = "New name (updates all assigned rules):"
    BtnRename       = "Rename"

    DupDlgTitle     = "Duplicate file names ({0} pcs)"
    DupDlgPrompt    = "The following files already exist in the target or have duplicate names in this batch. Choose an action:"
    DupReasonDisk   = "already exists in target"
    DupReasonBatch  = "duplicate name in batch"
    BtnDupRename    = "Rename (_1, _2...)"
    BtnDupSkip      = "Skip duplicates"
    BtnDupOverwrite = "Overwrite existing"
    BtnCancelAction = "Cancel action"

    ChangedPrefixTitle    = "Aspect ratio changed vs. filename ({0} pcs)"
    ChangedPrefixPrompt   = "The following photos already have an aspect ratio prefix in their name, but their current ratio differs (e.g. after cropping). Review changes:"
    ChangedPrefixLineNote = "old: {0} -> new: {1}"
    BtnReplacePrefix      = "Replace old ratio with new"
    BtnKeepOriginalNames  = "Keep original names"

    SumTitleErrors    = "Sorting result (with errors)"
    SumTitleAnomalies = "Sorting result (uncategorized photos warning)"
    SumTitleOk        = "Sorting result"
    SumTitleRenameOk  = "Renaming result"
    SumTitleUndo      = "Undo result"
    BtnOpenErrorLog   = "Open error log"
    BtnOK             = "OK"
    HelpTitle         = "Quick Guide - Photo Ratio Sorter"

    AppTitle        = "Photo Ratio Sorter"
    Card1Title      = "1. Working folder, target mode & file types"
    LblSource       = "Working folder:"
    BtnBrowse       = "Browse..."
    BtnScan         = "Scan content"
    LblTargetMode   = "Sort target:"
    RdoDestWork     = "Inside working folder"
    RdoDestEachSub  = "Inside each subfolder separately"
    RdoDestCustom   = "Custom target folder:"
    ChkSubfolders   = "Include subfolders"
    LblTarget       = "Target path:"
    ChkNoSubfolders = "Do not create subfolders (directly to target)"
    LblMode         = "Mode:"
    RdoCopy         = "Copy (safe test)"
    RdoMove         = "Move originals"
    RdoRenameOnly   = "Rename only (no sorting)"
    ChkPrefixRatio  = "Prefix ratio to filename (1.60_)"
    ChkPrefixTooltip = "Prepends calculated aspect ratio (e.g. 1.60_) to filename for grouping in Photoshop"
    LblTypes        = "File types found:"
    Card2Title      = "2. Aspect ratio rules & target folders"
    ColActive       = "Act."
    ColRule         = "Rule and calculated range"
    ColTargetSub    = "Target subfolder"
    ColStatus       = "Status"
    ColAction       = "Action"
    BtnAddRule      = "+ Add custom ratio rule"
    LblPoolTitle    = "Target folders:"
    BtnRenameFolder = "Rename selected folder"
    BtnReset        = "Restore defaults"
    BtnSettings     = "Settings"
    BtnAddContext   = "Add to context menu"
    BtnRemoveContext = "Remove from context menu"
    BtnUndo         = "Undo"
    TipUndo         = "Undo last completed action"
    BtnStartSort    = "START SORTING"
    BtnStartRename  = "START RENAMING"
    BtnStop         = "STOP"
    TipHelp         = "Open quick guide"
    StatusReady     = "Ready. Select a working folder and configure rules."

    TargetRenameOnlyDisplay   = "(Directly in original folder)"
    TargetRenameOnlyTip       = "Files will only be renamed in their original folder"
    TargetEachSubDisplay      = "(Each subfolder separately)"
    TipSelectFolderFirst      = "Select a folder in the list first."
    TipExistingFolderNoRename = "Existing folder on disk cannot be renamed."
    TipRenamePlannedFolder    = "Rename planned subfolder name"
    ScanSpinnerTick           = "{0} Scanning folder contents..."
    ScanDoneSummary           = "Scan complete: {0} images found ({1} types). Uncheck unwanted types."
    ScanEmptyFlp              = "No supported images found in the folder."
    ScanEmptyStatus           = "Scan complete: 0 supported files."
    ScanInvalidPathFlp        = "Select a valid working folder to view file types."
    ScanStartFlp              = "◐ Scanning files in folder..."
    FilterAllActive           = "Filtering total range: ALL RATIOS (from 1.00 to ∞ without limit)"
    FilterNoneActive          = "No rule is currently active for filtering."
    FilterFrom                = "from"
    FilterTo                  = "to"
    FilterFullCoverage        = "Filtering total range: from 1.00 to {0} (fully covered)"
    FilterSpansPrefix         = "Filtering total range: "
    FilterExactOnly           = "Filtering exact match points (=) only"
    AnomalyDetailHdr          = "Anomalies detected in rule definitions (gap check up to ratio {0}):`r`n"
    AnomalyGapTag             = "GAP (uncovered): {0}"
    AnomalyOverlapTag         = "OVERLAP: {0}"
    AnomalyBannerPrefix       = "WARNING - "
    AnomalyBannerMore         = "... (click for details)"
    AnomalyDetailTitle        = "Rule Range Anomalies Details"
    NoGapDefinedRule          = ">= 1 (no rule defined)"
    RuleStatusBlocked         = "Blocked"
    RuleStatusDisabled        = "Disabled"
    RuleStatusDirect          = "Direct"
    RuleStatusAll             = "ALL (100%)"
    RuleStatusMerged          = "Merged ({0}×)"
    RuleStatusCustom          = "Custom"
    TipEditRule               = "Edit rule"
    TipDeleteRule             = "Delete rule"
    ConfirmEnableAllTitle     = "All ratios"
    ConfirmEnableAllMsg       = "Enabling the 'All ratios' rule disables and locks all other filters (to avoid conflicts or loops). Continue?"

    BrowseSourceDesc           = "Select working folder"
    BrowseTargetDesc           = "Select target folder"
    InfoTitle                  = "Info"
    DoneTitle                  = "Done"
    ErrorTitle                 = "Error"
    WarningTitle               = "Warning"
    ForbiddenTitle             = "Forbidden"
    SelectFolderInList         = "Select a folder in the list on the right."
    CannotRenameExistingFolder = "Folder '{0}' already exists on disk (not created by this app). Existing folders cannot be renamed."
    FolderAlreadyExists        = "Name '{0}' already exists."
    ContextMenuLabel           = "Run Photo Ratio Sorter"
    ContextRemovedMsg          = "Entry removed from context menu."
    ContextAddedMsg            = "Added to context menu!"
    ContextErrorMsg            = "Context menu update error:`r`n{0}"
    ResetConfirmTitle          = "Restore"
    ResetConfirmMsg            = "Restore default rules (1x1, Up to 16:9, Panorama, All ratios), gap limit 3 and tolerance 0.005?"

    UndoCorruptMsg         = "History file last_action.json is corrupted (details in sorting_errors.log)."
    UndoDlgTitle           = "Undo last action"
    UndoConfirmHdr         = "CONFIRM UNDOING LAST ACTION`r`n"
    UndoTimestamp          = "Original action date & time: {0}"
    UndoOrigMode           = "Original mode: {0}"
    ModeRenameLabel        = "Rename only in folder"
    ModeMoveLabel          = "Move originals"
    ModeCopyLabel          = "Copy"
    UndoSourceDir          = "Source folder: {0}"
    UndoTargetRoot         = "Target:        {0}"
    UndoActRename          = "Action: {0} files will be renamed back to their original names:"
    UndoActMove            = "Action: {0} files will be moved back to their original locations:"
    UndoActCopy            = "Action: {0} newly created copies will be deleted (originals remain untouched):"
    UndoSkippedOverwritten = "  [SKIPPED - originally overwritten]: {0}"
    UndoDeleteCopyLine     = "  • DELETE copy: {0}"
    UndoDirsHeader         = "`r`nNewly created empty folders to be removed:"
    UndoOverwrittenWarn    = "`r`nWARNING: {0} file(s) were overwritten during the action – they cannot be safely restored and will be skipped."
    UndoFinalQuestion      = "`r`nDo you really want to undo this action?"
    BtnUndoExecute         = "Execute Undo"
    UndoDoneHeader         = "Undo completed.`r`n`r`n"
    UndoDoneRenamed        = "Files renamed back to original name: {0} pcs`r`n"
    UndoDoneMoved          = "Files restored to original location: {0} pcs`r`n"
    UndoDoneCopied         = "Copied files deleted: {0} pcs`r`n"
    UndoDoneDirs           = "New empty folders removed: {0} pcs"
    UndoDoneSkippedMod     = "`r`nSkipped (modified externally since sorting): {0} pcs"
    UndoDoneErrs           = "`r`nErrors/warnings: {0} (see sorting_errors.log)"
    UndoDoneStatus         = "Undo finished: files {0} pcs, folders {1} pcs, errors {2}."

    ClosingRunningTitle       = "Operation in progress"
    ClosingRunningMsg         = "Photo processing is currently running!`r`nDo you want to stop safely after the current file finishes?"
    StatusStopping            = "Stopping after current file..."
    ErrInvalidSource          = "Working folder does not exist or has an invalid path (max. 248 chars, no * ? < > | `")."
    ErrInvalidTarget          = "Target folder has an invalid path (max. 248 chars, no * ? < > | `")."
    ErrSameFolderNoSub        = "With 'Do not create subfolders', target folder must differ from the working folder."
    ErrNoActiveRule           = "You must have at least one active rule."
    ErrRuleInvalidFolder      = "Rule '{0}' has an invalid folder name."
    ErrAllRatiosWithOthers    = "Cannot have 'All ratios (both no limit)' active together with another filter!"
    ErrNoSupportedPhotos      = "No supported photos were found in the working folder."
    ErrNoTypeChecked          = "No file type is checked for processing."
    StatusSearching           = "Searching for files..."
    ErrNoFilesForTypes        = "No files found for the selected file types."
    StatusPreparing           = "Preparing ({0} / {1}): {2}"
    StatusAnalyzing           = "Analyzing ({0} / {1}): {2}"
    LabelDirect               = "(direct)"
    LabelCurrentFolder        = "(current folder)"
    StatusStoppedBeforeExec   = "Stopped before moving/copying."
    ErrAnalysisFailedTitle    = "Analysis failed with errors"
    ErrAnalysisNothingPlanned = "No photos could be scheduled for processing.`r`n"
    StatFilesFound            = "Files found: {0} pcs"
    StatReadErrors            = "Read errors / missing codecs: {0} pcs"
    StatOutOfRules            = "Outside active rules: {0} pcs"
    ErrCheckCodecsOrLog       = "`r`nCheck missing codecs in Settings or open the error log."
    StatusAnalysisErr         = "Analysis error: Found {0} | Read errors: {1} | Outside rules: {2}"
    RenameAllAlreadyOk        = "All found photos ({0} pcs) already have the correct aspect ratio in their filename."
    StatusAllAlreadyOk        = "Done. Found: {0} | Already named correctly: {1} pcs"
    MsgNoMatches              = "No photos match active rules."
    MsgOutOfRulesKept         = "`r`nOutside rules (kept in place): {0} pcs"
    StatusDoneZero            = "Done. Found: {0} | Processed: 0 pcs | Outside rules: {1}"
    StatusCanceledUser        = "Canceled by user."
    MsgNothingLeftAfterKeep   = "After keeping original names, no files remained for processing."
    StatusNothingToDo         = "Done. No changes to apply."
    PlanCatCurrentFolder      = "Current folder (rename only)"
    PlanCatEachSubSuffix      = "{0} (in each subfolder)"
    ModeExecRename            = "RENAME ORIGINALS (ADD RATIO)"
    ModeExecMove              = "MOVE ORIGINALS"
    ModeExecCopy              = "COPY"
    ConfirmTitle              = "Confirm before starting"
    ConfirmIntro              = "Analysis complete. Review the summary before starting:`r`n"
    ConfirmModeLine           = "Operation mode: {0}"
    ConfirmSourceLine         = "Source folder:  {0}"
    ConfirmTargetRename       = "Target:         Directly in original folder (no subfolders)"
    ConfirmTargetEachSub      = "Target:         Inside each subfolder separately (subfolders created next to photos)"
    ConfirmTargetLine         = "Target folder:  {0}"
    ConfirmPrefixLine         = "Prefix ratio to filename: YES (e.g. 1.60_...)"
    ConfirmCountLine          = "Files to process: {0} pcs`r`n"
    ConfirmBreakdown          = "Breakdown:"
    ConfirmAlreadyOk          = "`r`nAlready named correctly (skipped): {0} pcs"
    ConfirmOutOfRules         = "`r`nPhotos outside rules (kept in place): {0} pcs"
    ConfirmDuplicates         = "Duplicate files: {0} pcs (action: {1})"
    ConfirmQuestion           = "`r`nDo you really want to run {0}?"
    BtnProceed                = "Proceed"
    StatusCanceledBeforeExec  = "Operation canceled by user before execution."
    ProgRenaming              = "Renaming"
    ProgMoving                = "Moving"
    ProgCopying               = "Copying"
    CountKeyRenamed           = "Renamed in folder"
    CountKeyInSubfolders      = "{0} (in subfolders)"
    SumStopped                = "Operation was STOPPED before completion.`r`n"
    SumRenameErrs             = "Renaming completed with errors.`r`n"
    SumSortErrs               = "Sorting completed with errors.`r`n"
    SumRenameDone             = "Renaming completed successfully!`r`n"
    SumSortDone               = "Sorting completed successfully!`r`n"
    SumModeLine               = "Mode: {0}{1}"
    SumSkipDimSuffix          = " (All ratios - without reading resolution)"
    SumProcessed              = "Successfully processed: {0} pcs"
    SumSkippedDup             = "Skipped duplicates: {0} pcs"
    SumRenamedDup             = "Renamed duplicates: {0} pcs"
    SumReadProcErr            = "Read / processing errors: {0} pcs"
    SumOutOfRulesHdr          = "`r`n--- PHOTOS OUTSIDE RULES (unprocessed: {0} pcs) ---"
    SumOutOfRulesItem         = "  • {0}  [{1}, ratio {2}]"
    SumOverlapsHdr            = "`r`n--- PHOTOS IN OVERLAPS ({0} pcs) ---"
    SumOverlapsItem           = "  • {0}  [{1}, ratio {2}]  | Rules: {3} -> saved to: {4}"
    SumUndoSaved              = "`r`nHistory for 'Undo' button was saved."
    SumErrorsLogged           = "`r`nWARNING: Errors occurred ({0} pcs) and were written to sorting_errors.log."
    StatusFinal               = "Done. Processed: {0} pcs | Outside rules: {1} | In overlaps: {2} | Errors: {3}"
}

$script:BuiltinEnHelp = @(
    @{ Title = "1. Working and target folder (3 modes)"; Bullets = @(
        "Select a working folder with photos (or launch via right-click context menu on a folder).",
        "Mode 1: 'Inside working folder' – creates subfolders directly inside the working folder.",
        "Mode 2: 'Inside each subfolder separately' – sorts photos inside every subfolder into local categories where they sit (including loose photos in root).",
        "Mode 3: 'Custom target folder' – sorts into another folder on disk (with optional 'Do not create subfolders').",
        "Drive root protection: saving directly to C:\, D:\ or G:\ is blocked; the app offers to create a new subfolder instead."
    )},
    @{ Title = "2. Aspect ratio rules, tolerance & gap checking"; Bullets = @(
        "Default bands: 1x1 Square, Up to 16:9, and Panorama (above 16:9).",
        "Green text shows the combined total range of active filters up to the limit from Settings (default 3).",
        "'WARNING - GAP' appears only if defined rules leave uncovered space between 1.00 and the limit.",
        "Boundary tolerance (Settings, default 0.005): closed bounds (>=, <=) include small crop variations (±1–2 px) so near-16:9 photos stay grouped together instead of splitting.",
        "Edit rule (pencil icon): enter a ratio (16:9, 20x10) or number (1 to 100). Leaving a bound empty auto-snaps it to the neighboring rule."
    )},
    @{ Title = "3. 'All ratios' mode (both no limit)"; Bullets = @(
        "Useful for collecting all photos from subfolders into a single target folder.",
        "When enabled, other filters lock to prevent loops. If ratio prefixing is turned off, image dimensions are not read for maximum disk speed."
    )},
    @{ Title = "4. Ratio prefix (1.60_) & 'Rename only' mode"; Bullets = @(
        "'Prefix ratio to filename (1.60_)' is enabled by default when sorting. It prepends the 2-decimal aspect ratio so tools like Photoshop Contact Sheet II group equal ratios together.",
        "Re-running: if a file already starts with the same ratio (e.g. 1.60_), it is not duplicated. If the photo was cropped to a different ratio, a bulk review dialog lets you replace the old ratio or keep original names.",
        "'Rename only (no sorting)' mode skips category folders and renames original files directly in place."
    )},
    @{ Title = "5. Target folders list (right side)"; Bullets = @(
        "Only active target folders are shown: bold = custom (1 rule), orange bold = merged (2+ rules).",
        "Folders that already existed on disk before running cannot be renamed. Empty target folders are never created."
    )},
    @{ Title = "6. Confirmation, Undo & moving the app"; Bullets = @(
        "Before every run, a confirmation summary is shown. During execution, 'START' turns into red 'STOP'.",
        "'Undo' reverts the last action (deletes new copies, moves files back, or restores original filenames after renaming, and removes newly created empty folders). Externally modified files are safely skipped.",
        "Moving the app: if you move the app folder elsewhere, click 'Remove from context menu' and then 'Add to context menu' from the new location."
    )}
)

$script:BuiltinSkStrings = @{
    AlreadyRunningSortingTitle = "Proces prebieha"
    AlreadyRunningSortingMsg   = "Triedič fotiek už beží (PID: {0}) a práve triedi fotky.`r`nPrebiehajúci proces nebol prerušený."
    AlreadyRunningTitle        = "Aplikácia už beží"
    AlreadyRunningMsg          = "Triedič fotiek už beží v inom okne (PID: {0})."
    IpcLoadNewPrompt           = "Aplikácia je už otvorená (nečinná).`r`nChceš do nej načítať nový priečinok:`r`n{0}`r`n`r`n(Áno = načítať nový | Nie = ponechať aktuálne okno)"
    IpcAlreadyOpenSame         = "Aplikácia Triedič fotiek je už otvorená."
    IpcAlreadyOpenNoMulti      = "Aplikácia Triedič fotiek je už otvorená (nie je povolené otvoriť viac okien naraz)."

    Rule1x1Name        = "1x1 štvorec"
    RuleUpTo16x9Name   = "Do 16:9"
    RulePanoramaName   = "Panoráma"
    RuleAllName        = "Všetky rozmery"
    Rule1x1Folder      = "1x1_Stvorec"
    RuleUpTo16x9Folder = "Do_16x9"
    RulePanoramaFolder = "Panorama"
    RuleAllFolder      = "Vsetky_fotky"
    CondAllRatios      = "všetky rozmery (bez limitu)"
    CondAnd            = "a"
    CondAndAlso        = "a zároveň"
    OpNoLimit          = "bez limitu"
    AutoNoLimit        = "auto: bez limitu"
    RatioLabel         = "pomer"

    CodecNoteHEIF      = "Potrebné pre iPhone fotky (.heic) a .avif"
    CodecNoteHEVC      = "Vyžadované spolu s HEIF pre väčšinu .heic fotiek"
    CodecNoteWEBP      = "Potrebné pre .webp obrázky"
    CodecNoteAV1       = "Potrebné pre .avif obrázky"
    CodecNoteRAW       = "Potrebné pre RAW formáty (CR2, CR3, NEF, ARW, DNG...)"
    CodecsDlgTitle     = "Podpora formátov a kodekov vo Windows"
    CodecsIntroMissing = "V priečinku sú fotky vyžadujúce doplnkový kodek Windows. Bez inštalácie sa ich rozmery nemusia dať prečítať (alebo použi režim 'Všetky rozmery' bez prefixu):"
    CodecsIntroList    = "Prehľad nainštalovaných Windows rozšírení pre čítanie moderných a RAW formátov:"
    CodecInstalled     = "Nainštalované"
    CodecMissing       = "Chýba"
    BtnContinueAnyway  = "Pokračovať aj tak"
    BtnCancel          = "Zrušiť"
    BtnClose           = "Zavrieť"

    DriveRootTitle       = "Ochrana koreňového adresára"
    DriveRootPrompt      = "Do koreňa disku ({0}) nie je možné ukladať súbory priamo.`r`nZadaj názov nového podpriečinka, ktorý sa v ňom vytvorí:"
    DriveRootDefaultName = "Triedene_fotky"
    BtnCreateAndUse      = "Vytvoriť a použiť"
    InvalidFolderTitle   = "Neplatný názov"
    InvalidFolderMsg     = "Zadaj platný názov priečinka (max. 80 znakov, bez \ / : * ? `" < > |)."

    SettingsTitle             = "Nastavenia aplikácie"
    SettingsLangLabel         = "Jazyk rozhrania:"
    SettingsLangAuto          = "Automaticky (podľa Windows)"
    SettingsLangRestartNote   = "Poznámka: Zmena jazyka sa prejaví po reštarte aplikácie."
    SettingsMaxGapLabel       = "Max. kontrolovaný pomer pre diery:"
    SettingsNoLimit           = "Bez limitu (kontrolovať až po nekonečno)"
    SettingsGapHint           = "Nad túto hodnotu (predvolene 3, max. 100) sa prázdny priestor nehlási ako diera."
    SettingsTolLabel          = "Rezerva na hraniciach pravidiel:"
    SettingsTolInvalid        = "Zadaj platnú rezervu od 0 do 0.1 (napr. 0.005)."
    SettingsTolExample        = "Príklad pri dlhšej strane 1000 px: rezerva {0} ≈ ±{1} px pri 16:9 (±{2} px pri 4:3, ±{3} px pri 1:1)"
    SettingsTolInvalidPreview = "Neplatná hodnota rezervy (zadaj 0 až 0.1, napr. 0.005)"
    SettingsCodecsBtn         = "Skontrolovať kodeky (HEIC / WebP / RAW)..."
    BtnSave                   = "Uložiť"
    InvalidValTitle           = "Neplatná hodnota"
    InvalidGapValMsg          = "Zadaj platnú hodnotu > 1 a <= 100 (napr. 3 alebo 4:1)."

    AnomalyPromptTitle    = "Upozornenie na dieru alebo prekrytie"
    AnomalyPromptIntro    = "Uloženie tohto pravidla by spôsobilo nasledujúce anomálie v definícii pravidiel:`r`n"
    AnomalyOverlapLine    = "  • PREKRYTIE: {0}"
    AnomalyGapLine        = "  • DIERA (nepokryté): {0}"
    AnomalyHealProposal   = "`r`nNávrh automatickej opravy: {0}"
    HealSplit             = "'{0}' rozdelené okolo {1}"
    HealSplitTwo          = "'{0}' rozdelené na 2 časti"
    HealAdjusted          = "'{0}' na {1}"
    BtnAutoAdjustNeighbor = "Automaticky prispôsobiť suseda"
    BtnEditValueSign      = "Upraviť hodnotu / znamienko"
    BtnKeepWithAnomaly    = "Potvrdiť aj s anomáliou"
    DeleteRuleTitle       = "Vymazať pravidlo '{0}'"
    DeleteRulePrompt      = "Vymazaním pravidla '{0} ({1})' môže v rozsahoch vzniknúť diera.`r`nAko chceš naložiť s chýbajúcou časťou?"
    BtnExtendLower        = "Rozšíriť nižší profil '{0}' na ({1})"
    BtnExtendHigher       = "Rozšíriť vyšší profil '{0}' na ({1})"
    BtnDeleteNoExtend     = "Vymazať bez rozšírenia"

    ErrExactVal              = "Zadaj platnú hodnotu (1 až 100) pre presnú zhodu (=)."
    ErrCond1                 = "Neplatný zápis v Podmienke 1 (napr. 16:9 alebo 1.78, rozsah 1 až 100)."
    ErrCond2                 = "Neplatný zápis v Podmienke 2 (napr. 20:9 alebo 2.22, rozsah 1 až 100)."
    ErrUpperLower            = "Horná hranica ({0}) musí byť väčšia ako dolná ({1})!"
    RuleDlgEditTitle         = "Upraviť pravidlo"
    RuleDlgNewTitle          = "Nové vlastné pravidlo"
    RuleDlgDefaultName       = "Široké 16:9 - 20:9"
    RuleDlgDefaultFolder     = "Vlastny_priecinok"
    RuleNameLabel            = "Názov pravidla:"
    RuleHint                 = "Zadaj pomer (napr. 16:9, 20x10) alebo číslo (1 až 100). Prázdne pole sa doplní automaticky:"
    RuleCond1                = "Podmienka 1:"
    RuleCond2                = "Podmienka 2:"
    RuleTargetSubfolder      = "Cieľový podpriečinok:"
    BtnSaveRule              = "Uložiť pravidlo"
    RuleInvalidWord          = "neplatný"
    RulePrevExact            = "Výsledok: pomer = {0}  (presná zhoda ±0.0005)"
    RulePrevAllWarn          = "UPOZORNENIE: Aplikuje sa na VŠETKY rozmery fotiek (konflikt s ostatnými filtrami)! Pri aktivácii sa ostatné filtre vypnú a uzamknú."
    RulePrevResult           = "Výsledok: "
    MissingNameTitle         = "Chýba názov"
    MissingNameMsg           = "Zadaj názov pravidla (max. 60 znakov)."
    InvalidSubfolderMsg      = "Názov podpriečinka '{0}' je neplatný (max. 80 znakov, bez \ / : * ? `" < > |)."
    InvalidRangeTitle        = "Neplatný rozsah"
    AllRatiosConflictTitle   = "Konflikt filtra 'Všetky rozmery'"
    AllRatiosConflictMsg     = "Pravidlo 'obidve bez limitu' sa aplikuje na VŠETKY rozmery a je v konflikte s ostatnými aktívnymi filtrami.`r`nAby nevznikla slučka, nie je možné mať aktívny žiadny iný filter."
    BtnActivateDisableOthers = "Aktivovať a vypnúť ostatné"
    BtnSaveDisabled          = "Uložiť ako vypnuté"

    RenameDlgTitle  = "Premenovať priečinok"
    RenameDlgPrompt = "Nový názov (zmení sa pre všetky priradené pravidlá):"
    BtnRename       = "Premenovať"

    DupDlgTitle     = "Duplicitné názvy súborov ({0} ks)"
    DupDlgPrompt    = "Nasledujúce súbory už v cieli existujú alebo majú rovnaký názov v dávke. Vyber akciu:"
    DupReasonDisk   = "už existuje v cieli"
    DupReasonBatch  = "rovnaký názov v dávke"
    BtnDupRename    = "Premenovať (_1, _2...)"
    BtnDupSkip      = "Preskočiť duplicity"
    BtnDupOverwrite = "Prepísať existujúce"
    BtnCancelAction = "Zrušiť akciu"

    ChangedPrefixTitle    = "Zmenený pomer strán oproti názvu ({0} ks)"
    ChangedPrefixPrompt   = "Nasledujúce fotky už majú v názve zapísaný pomer strán, ale ich aktuálny pomer je iný (napr. po orezaní). Skontroluj zmenu:"
    ChangedPrefixLineNote = "pôvodný: {0} -> nový: {1}"
    BtnReplacePrefix      = "Nahradiť starý pomer novým"
    BtnKeepOriginalNames  = "Ponechať pôvodné názvy"

    SumTitleErrors    = "Výsledok triedenia (s chybami)"
    SumTitleAnomalies = "Výsledok triedenia (upozornenie na nezaradené fotky)"
    SumTitleOk        = "Výsledok triedenia"
    SumTitleRenameOk  = "Výsledok premenovania"
    SumTitleUndo      = "Výsledok vrátenia (Späť)"
    BtnOpenErrorLog   = "Otvoriť log chýb"
    BtnOK             = "OK"
    HelpTitle         = "Rýchly návod - Triedič fotiek"

    AppTitle        = "Triedič fotiek podľa pomeru strán"
    Card1Title      = "1. Pracovný priečinok, režim cieľa a typy súborov"
    LblSource       = "Pracovný priečinok:"
    BtnBrowse       = "Prehľadávať..."
    BtnScan         = "Skenovať obsah"
    LblTargetMode   = "Cieľ triedenia:"
    RdoDestWork     = "V pracovnom priečinku"
    RdoDestEachSub  = "V každom podpriečinku zvlášť"
    RdoDestCustom   = "Vlastný cieľový priečinok:"
    ChkSubfolders   = "Prehľadávať aj podpriečinky"
    LblTarget       = "Cieľová cesta:"
    ChkNoSubfolders = "Nevytvárať podpriečinky (priamo do cieľa)"
    LblMode         = "Režim:"
    RdoCopy         = "Kopírovať (bezpečný test)"
    RdoMove         = "Presunúť originály"
    RdoRenameOnly   = "Iba premenovať (bez triedenia)"
    ChkPrefixRatio  = "Pridať pomer pred názov (1.60_)"
    ChkPrefixTooltip = "Pridá vypočítaný pomer strán (napr. 1.60_) na začiatok názvu súboru pre zoskupenie v Photoshope"
    LblTypes        = "Typy v priečinku:"
    Card2Title      = "2. Pravidlá pomeru strán a cieľové priečinky"
    ColActive       = "Akt."
    ColRule         = "Pravidlo a vypočítaný rozsah"
    ColTargetSub    = "Cieľový podpriečinok"
    ColStatus       = "Stav"
    ColAction       = "Akcia"
    BtnAddRule      = "+ Pridať vlastné pravidlo pomeru"
    LblPoolTitle    = "Cieľové priečinky:"
    BtnRenameFolder = "Premenovať označený priečinok"
    BtnReset        = "Obnoviť predvolené"
    BtnSettings     = "Nastavenia"
    BtnAddContext   = "Pridať do pravého kliku"
    BtnRemoveContext = "Odobrať z pravého kliku"
    BtnUndo         = "Späť"
    TipUndo         = "Vrátiť poslednú dokončenú akciu"
    BtnStartSort    = "SPUSTIŤ TRIEDENIE"
    BtnStartRename  = "SPUSTIŤ PREMENOVANIE"
    BtnStop         = "ZASTAVIŤ"
    TipHelp         = "Otvoriť rýchly návod"
    StatusReady     = "Pripravené. Vyber pracovný priečinok a nastav rozdelenie."

    TargetRenameOnlyDisplay   = "(Priamo v pôvodnom priečinku)"
    TargetRenameOnlyTip       = "Súbory sa iba premenujú v ich pôvodnom priečinku"
    TargetEachSubDisplay      = "(Každý podpriečinok zvlášť)"
    TipSelectFolderFirst      = "Najprv označ priečinok v zozname."
    TipExistingFolderNoRename = "Existujúci priečinok na disku nie je povolené premenovať."
    TipRenamePlannedFolder    = "Premenovať plánovaný názov podpriečinka"
    ScanSpinnerTick           = "{0} Skenujem obsah priečinka..."
    ScanDoneSummary           = "Skenovanie hotové: nájdených {0} obrázkov ({1} typov). Odškrtni nechcené."
    ScanEmptyFlp              = "V priečinku sa nenašli žiadne podporované obrázky."
    ScanEmptyStatus           = "Skenovanie hotové: 0 podporovaných súborov."
    ScanInvalidPathFlp        = "Vyber platný pracovný priečinok pre zobrazenie typov súborov."
    ScanStartFlp              = "◐ Skenujem súbory v priečinku..."
    FilterAllActive           = "Filtrujeme celkový rozsah: VŠETKY ROZMERY (od 1.00 do ∞ bez obmedzenia)"
    FilterNoneActive          = "Nie je aktívne žiadne pravidlo na filtrovanie."
    FilterFrom                = "od"
    FilterTo                  = "do"
    FilterFullCoverage        = "Filtrujeme celkový rozsah: od 1.00 do {0} (kompletne pokryté)"
    FilterSpansPrefix         = "Filtrujeme celkový rozsah: "
    FilterExactOnly           = "Filtrujeme len jednotlivé body (presná zhoda =)"
    AnomalyDetailHdr          = "Zistené anomálie v definícii pravidiel (kontrola dier do pomeru {0}):`r`n"
    AnomalyGapTag             = "DIERA (nepokryté): {0}"
    AnomalyOverlapTag         = "PREKRYTIE: {0}"
    AnomalyBannerPrefix       = "POZOR - "
    AnomalyBannerMore         = "... (klikni pre detail)"
    AnomalyDetailTitle        = "Detail anomálií v rozsahoch"
    NoGapDefinedRule          = ">= 1 (žiadne definované pravidlo)"
    RuleStatusBlocked         = "Blokované"
    RuleStatusDisabled        = "Vypnuté"
    RuleStatusDirect          = "Priamo"
    RuleStatusAll             = "VŠETKY (100%)"
    RuleStatusMerged          = "Zlúčený ({0}×)"
    RuleStatusCustom          = "Vlastný"
    TipEditRule               = "Upraviť pravidlo"
    TipDeleteRule             = "Vymazať pravidlo"
    ConfirmEnableAllTitle     = "Všetky rozmery"
    ConfirmEnableAllMsg       = "Zapnutím pravidla pre všetky rozmery sa vypnú a uzamknú ostatné filtre (aby nevznikol konflikt ani slučka). Pokračovať?"

    BrowseSourceDesc           = "Vyber pracovný priečinok"
    BrowseTargetDesc           = "Vyber cieľový priečinok"
    InfoTitle                  = "Info"
    DoneTitle                  = "Hotovo"
    ErrorTitle                 = "Chyba"
    WarningTitle               = "Upozornenie"
    ForbiddenTitle             = "Zakázané"
    SelectFolderInList         = "Vyber priečinok v zozname vpravo."
    CannotRenameExistingFolder = "Priečinok '{0}' už na disku existuje (nevytvorila ho aplikácia). Existujúce priečinky nie je možné premenovať."
    FolderAlreadyExists        = "Názov '{0}' už existuje."
    ContextMenuLabel           = "Spustiť Triedič fotiek"
    ContextRemovedMsg          = "Položka odstránená z pravého kliku."
    ContextAddedMsg            = "Pridané do pravého kliku!"
    ContextErrorMsg            = "Chyba úpravy menu:`r`n{0}"
    ResetConfirmTitle          = "Obnoviť"
    ResetConfirmMsg            = "Obnoviť predvolené profily (1x1, Do 16:9, Panoráma, Všetky rozmery), hranicu dier 3 a rezervu 0.005?"

    UndoCorruptMsg         = "Súbor histórie last_action.json je poškodený (detail v sorting_errors.log)."
    UndoDlgTitle           = "Vrátiť poslednú akciu (Späť)"
    UndoConfirmHdr         = "POTVRDENIE VRÁTENIA POSLEDNEJ AKCIE (SPÄŤ)`r`n"
    UndoTimestamp          = "Dátum a čas pôvodnej akcie: {0}"
    UndoOrigMode           = "Pôvodný režim: {0}"
    ModeRenameLabel        = "Iba premenovanie v priečinku"
    ModeMoveLabel          = "Presun originálov"
    ModeCopyLabel          = "Kopírovanie"
    UndoSourceDir          = "Zdrojový priečinok: {0}"
    UndoTargetRoot         = "Cieľ:              {0}"
    UndoActRename          = "Čo sa vykoná: Premenuje sa späť {0} súborov na pôvodný názov:"
    UndoActMove            = "Čo sa vykoná: Presunie sa späť {0} súborov na pôvodné miesto:"
    UndoActCopy            = "Čo sa vykoná: Vymaže sa {0} novovytvorených kópií (originály ostávajú):"
    UndoSkippedOverwritten = "  [PRESKOČÍ SA - pôvodne prepísaný]: {0}"
    UndoDeleteCopyLine     = "  • ZMAZAŤ kópiu: {0}"
    UndoDirsHeader         = "`r`nNovovytvorené prázdne priečinky, ktoré sa odstránia:"
    UndoOverwrittenWarn    = "`r`nUPOZORNENIE: {0} súbor(ov) bolo pri akcii prepísaných – tie sa nedajú bezpečne vrátiť a budú preskočené."
    UndoFinalQuestion      = "`r`nNaozaj chceš túto akciu vrátiť späť?"
    BtnUndoExecute         = "Vykonať Späť"
    UndoDoneHeader         = "Vrátenie akcie (Späť) dokončené.`r`n`r`n"
    UndoDoneRenamed        = "Premenovaných súborov späť na pôvodný názov: {0} ks`r`n"
    UndoDoneMoved          = "Vrátených súborov na pôvodné miesto: {0} ks`r`n"
    UndoDoneCopied         = "Zmazaných kópií súborov: {0} ks`r`n"
    UndoDoneDirs           = "Odstránených nových prázdnych priečinkov: {0} ks"
    UndoDoneSkippedMod     = "`r`nPreskočených (medzitým upravené súbory): {0} ks"
    UndoDoneErrs           = "`r`nPočet chýb/upozornení: {0} (pozri sorting_errors.log)"
    UndoDoneStatus         = "Akcia Späť dokončená: súbory {0} ks, priečinky {1} ks, chýb {2}."

    ClosingRunningTitle       = "Prebieha práca"
    ClosingRunningMsg         = "Práve prebieha triedenie fotiek!`r`nChceš operáciu bezpečne zastaviť po dokončení aktuálneho súboru?"
    StatusStopping            = "Zastavujem po aktuálnom súbore..."
    ErrInvalidSource          = "Pracovný priečinok neexistuje alebo má neplatnú cestu (max. 248 znakov, bez * ? < > | `")."
    ErrInvalidTarget          = "Cieľový priečinok má neplatnú cestu (max. 248 znakov, bez * ? < > | `")."
    ErrSameFolderNoSub        = "Pri voľbe 'Nevytvárať podpriečinky' musí byť cieľový priečinok iný ako pracovný priečinok."
    ErrNoActiveRule           = "Musíš mať aktívne aspoň jedno pravidlo."
    ErrRuleInvalidFolder      = "Pravidlo '{0}' má neplatný názov priečinka."
    ErrAllRatiosWithOthers    = "Nie je možné mať aktívne pravidlo 'Všetky rozmery (obidve bez limitu)' spolu s iným filtrom!"
    ErrNoSupportedPhotos      = "V pracovnom priečinku sa nenašli žiadne podporované fotky."
    ErrNoTypeChecked          = "Nemáš zaškrtnutý žiadny typ súboru na spracovanie."
    StatusSearching           = "Vyhľadávam súbory..."
    ErrNoFilesForTypes        = "Pre vybrané typy sa nenašli žiadne súbory."
    StatusPreparing           = "Pripravujem ({0} / {1}): {2}"
    StatusAnalyzing           = "Analyzujem ({0} / {1}): {2}"
    LabelDirect               = "(priamo)"
    LabelCurrentFolder        = "(aktuálny priečinok)"
    StatusStoppedBeforeExec   = "Zastavené pred presunom/kopírovaním."
    ErrAnalysisFailedTitle    = "Analýza zlyhala s chybami"
    ErrAnalysisNothingPlanned = "Žiadne fotky sa nepodarilo naplánovať na spracovanie.`r`n"
    StatFilesFound            = "Nájdených súborov: {0} ks"
    StatReadErrors            = "Chyby čítania / chýbajúce kodeky: {0} ks"
    StatOutOfRules            = "Mimo aktívnych pravidiel: {0} ks"
    ErrCheckCodecsOrLog       = "`r`nSkontroluj chýbajúce kodeky v Nastaveniach alebo otvor log chýb."
    StatusAnalysisErr         = "Chyba analýzy: Nájdených {0} | Chýb čítania: {1} | Mimo pravidiel: {2}"
    RenameAllAlreadyOk        = "Všetky nájdené fotky ({0} ks) už majú v názve správny pomer strán."
    StatusAllAlreadyOk        = "Hotovo. Nájdených: {0} | Už správne pomenované: {1} ks"
    MsgNoMatches              = "Žiadne fotky nezodpovedajú aktívnym pravidlám."
    MsgOutOfRulesKept         = "`r`nMimo pravidiel (ponechané): {0} ks"
    StatusDoneZero            = "Hotovo. Nájdených: {0} | Spracovaných: 0 ks | Mimo pravidiel: {1}"
    StatusCanceledUser        = "Zrušené používateľom."
    MsgNothingLeftAfterKeep   = "Po ponechaní pôvodných názvov nezostali žiadne súbory na spracovanie."
    StatusNothingToDo         = "Hotovo. Žiadne zmeny na vykonanie."
    PlanCatCurrentFolder      = "Aktuálny priečinok (len premenovanie)"
    PlanCatEachSubSuffix      = "{0} (v každom podpriečinku)"
    ModeExecRename            = "PREMENOVAŤ ORIGINÁLY (PRIDAŤ POMER)"
    ModeExecMove              = "PRESUNÚŤ ORIGINÁLY"
    ModeExecCopy              = "KOPÍROVAŤ"
    ConfirmTitle              = "Potvrdenie pred spustením"
    ConfirmIntro              = "Analýza je dokončená. Skontroluj zhrnutie pred spustením akcie:`r`n"
    ConfirmModeLine           = "Režim operácie: {0}"
    ConfirmSourceLine         = "Zdrojový priečinok: {0}"
    ConfirmTargetRename       = "Cieľ:              Priamo v pôvodnom priečinku (bez triedenia do podpriečinkov)"
    ConfirmTargetEachSub      = "Cieľ:              V každom podpriečinku zvlášť (vytvoria sa podpriečinky priamo pri fotkách)"
    ConfirmTargetLine         = "Cieľový priečinok:  {0}"
    ConfirmPrefixLine         = "Prilepenie pomeru pred názov: ÁNO (napr. 1.60_...)"
    ConfirmCountLine          = "Počet fotiek na spracovanie: {0} ks`r`n"
    ConfirmBreakdown          = "Rozpis:"
    ConfirmAlreadyOk          = "`r`nUž správne pomenované (preskočené): {0} ks"
    ConfirmOutOfRules         = "`r`nFotky mimo pravidiel (zostanú na mieste): {0} ks"
    ConfirmDuplicates         = "Duplicitné súbory: {0} ks (akcia: {1})"
    ConfirmQuestion           = "`r`nNaozaj chceš spustiť {0}?"
    BtnProceed                = "Pokračovať"
    StatusCanceledBeforeExec  = "Operácia zrušená používateľom pred vykonaním."
    ProgRenaming              = "Premenúvam"
    ProgMoving                = "Presúvam"
    ProgCopying               = "Kopírujem"
    CountKeyRenamed           = "Premenované v priečinku"
    CountKeyInSubfolders      = "{0} (v podpriečinkoch)"
    SumStopped                = "Operácia bola ZASTAVENÁ pred dokončením.`r`n"
    SumRenameErrs             = "Premenovanie dokončené s chybami.`r`n"
    SumSortErrs               = "Triedenie dokončené s chybami.`r`n"
    SumRenameDone             = "Premenovanie úspešne dokončené!`r`n"
    SumSortDone               = "Triedenie úspešne dokončené!`r`n"
    SumModeLine               = "Režim: {0}{1}"
    SumSkipDimSuffix          = " (Všetky rozmery - bez čítania rozlíšenia)"
    SumProcessed              = "Úspešne spracovaných: {0} ks"
    SumSkippedDup             = "Preskočených duplicít: {0} ks"
    SumRenamedDup             = "Premenovaných duplicít: {0} ks"
    SumReadProcErr            = "Chyby čítania / spracovania: {0} ks"
    SumOutOfRulesHdr          = "`r`n--- FOTKY MIMO PRAVIDIEL (nespracované: {0} ks) ---"
    SumOutOfRulesItem         = "  • {0}  [{1}, pomer {2}]"
    SumOverlapsHdr            = "`r`n--- FOTKY V PREKRYTIACH ({0} ks) ---"
    SumOverlapsItem           = "  • {0}  [{1}, pomer {2}]  | Pravidlá: {3} -> uložené do: {4}"
    SumUndoSaved              = "`r`nHistória pre tlačidlo 'Späť' bola uložená."
    SumErrorsLogged           = "`r`nPOZOR: Vyskytli sa chyby ({0} ks) a boli zapísané do sorting_errors.log."
    StatusFinal               = "Hotovo. Spracovaných: {0} ks | Mimo pravidiel: {1} | V prekrytiach: {2} | Chýb: {3}"
}

$script:BuiltinSkHelp = @(
    @{ Title = "1. Pracovný a cieľový priečinok (3 režimy)"; Bullets = @(
        "Vyber pracovný priečinok s fotkami (alebo spusti aplikáciu pravým klikom na priečinok).",
        "Režim 1: 'V pracovnom priečinku' – vytvorí podpriečinky priamo v pracovnom priečinku.",
        "Režim 2: 'V každom podpriečinku zvlášť' – roztriedi fotky v každom podpriečinku do vlastných kategórií priamo tam, kde ležia (vrátane voľných fotiek v koreni).",
        "Režim 3: 'Vlastný cieľový priečinok' – triedi do iného priečinka na disku (vrátane voľby 'Nevytvárať podpriečinky').",
        "Ochrana koreňa disku: pri ukladaní priamo do C:\, D:\ alebo G:\ program nepovolí nahrať súbory do koreňa, ale ponúkne vytvoriť nový podpriečinok."
    )},
    @{ Title = "2. Pravidlá pomeru strán, rezerva a kontrola dier"; Bullets = @(
        "Predvolene sú nastavené 3 pásma: 1x1 štvorec, Do 16:9 a Panoráma (nad 16:9).",
        "Zelený text zobrazuje spojený celkový rozsah aktívnych filtrov po limit z Nastavení (predvolene 3).",
        "Hláška 'POZOR - DIERA' sa zobrazí len vtedy, ak definované pravidlá nepokryjú rozsah od 1.00 po limit.",
        "Rezerva na hraniciach (Nastavenia, predvolene 0.005): uzavreté hranice (>=, <=) zahrnú drobné odchýlky pri orezaní (±1–2 px), takže fotky okolo 16:9 ostanú pohromade v jednej kategórii.",
        "Úprava pravidla (ikona ceruzky): zadaj pomer (16:9, 20x10) alebo číslo (1 až 100). Prázdne pole sa automaticky prispôsobí susednému pravidlu."
    )},
    @{ Title = "3. Režim 'Všetky rozmery' (obidve bez limitu)"; Bullets = @(
        "Slúži na rýchle zozbieranie všetkých fotiek z podpriečinkov do jedného priečinka.",
        "Pri zapnutí sa ostatné filtre uzamknú (proti slučke). Ak je vypnuté pridanie pomeru pred názov, rozmery sa nečítajú a kopíruje/presúva sa maximálnou rýchlosťou disku."
    )},
    @{ Title = "4. Prilepenie pomeru pred názov (1.60_) a režim 'Iba premenovať'"; Bullets = @(
        "Voľba 'Pridať pomer pred názov (1.60_)' je pri triedení predvolene zapnutá. Doplní pomer strán na 2 desatinné miesta s bodkou pred názov súboru, takže Photoshop (Contact Sheet II) zoskupí fotky s rovnakým pomerom vedľa seba.",
        "Opakované spustenie: ak už fotka začína rovnakým pomerom (napr. 1.60_), prefix sa neduplikuje. Ak sa fotka medzitým orezala na iný pomer, zobrazí sa hromadná kontrola s možnosťou nahradiť starý pomer novým alebo ponechať pôvodný názov.",
        "Režim 'Iba premenovať (bez triedenia)': nepreraďuje fotky do podpriečinkov, iba premenuje pôvodné súbory priamo v ich priečinku pridaním pomeru pred názov."
    )},
    @{ Title = "5. Cieľové priečinky (vpravo)"; Bullets = @(
        "Zobrazujú sa len aktívne priečinky: tučné písmo = vlastný (1 pravidlo), oranžové tučné = zlúčený (2+ pravidiel).",
        "Priečinky, ktoré už na disku existovali pred spustením, nie je povolené premenovať. Nami vytvorené prázdne priečinky na disku nevzniknú."
    )},
    @{ Title = "6. Potvrdenie, Späť (Undo) a presun aplikácie"; Bullets = @(
        "Pred každým spustením sa zobrazí okno s rozpisom a potvrdením. Tlačidlo 'SPUSTIŤ' sa počas behu zmení na červené 'ZASTAVIŤ'.",
        "Tlačidlo 'Späť' vráti poslednú akciu (zmaže nové kópie, vráti presunuté súbory alebo obnoví pôvodné názvy po premenovaní a zmaže nami vytvorené prázdne priečinky). Ak bol súbor medzitým upravený, bezpečne ho preskočí.",
        "Presun aplikácie: ak priečinok s aplikáciou presunieš inam, v apke na novom mieste klikni na 'Odobrať z pravého kliku' a znova na 'Pridať do pravého kliku'."
    )}
)

$script:AvailableLanguages = [ordered]@{}
$script:LocStrings = @{}
$script:LocHelp    = @()
$script:ActiveLangCode = "en"
$script:LanguageSetting = "Auto"

function Initialize-Localization([string]$RequestedLang = "Auto") {
    $script:AvailableLanguages.Clear()
    $script:AvailableLanguages["en"] = [PSCustomObject]@{
        Code="en"; Name="English"; MatchCultures=@("en"); Strings=$script:BuiltinEnStrings; HelpSections=$script:BuiltinEnHelp
    }
    $script:AvailableLanguages["sk"] = [PSCustomObject]@{
        Code="sk"; Name="Slovenčina"; MatchCultures=@("sk", "cs"); Strings=$script:BuiltinSkStrings; HelpSections=$script:BuiltinSkHelp
    }

    if (Test-Path -LiteralPath $LangDir -PathType Container) {
        $langFiles = Get-ChildItem -LiteralPath $LangDir -Filter "*.json" -File -ErrorAction SilentlyContinue | Sort-Object Name
        foreach ($lf in $langFiles) {
            try {
                $parsed = (Get-Content -LiteralPath $lf.FullName -Raw -Encoding UTF8) | ConvertFrom-Json
                if ($null -eq $parsed) { continue }
                $code = if ($null -ne $parsed.Meta -and -not [string]::IsNullOrWhiteSpace([string]$parsed.Meta.Code)) {
                    ([string]$parsed.Meta.Code).Trim().ToLowerInvariant()
                } else {
                    [System.IO.Path]::GetFileNameWithoutExtension($lf.Name).ToLowerInvariant()
                }
                $name = if ($null -ne $parsed.Meta -and -not [string]::IsNullOrWhiteSpace([string]$parsed.Meta.Name)) {
                    [string]$parsed.Meta.Name
                } else { $code }
                $cultures = @()
                if ($null -ne $parsed.Meta -and $null -ne $parsed.Meta.MatchCultures) {
                    $cultures = @($parsed.Meta.MatchCultures | ForEach-Object { ([string]$_).Trim().ToLowerInvariant() } | Where-Object { $_ -ne "" })
                }
                if ($cultures.Count -eq 0) { $cultures = @($code) }

                $strMap = @{}
                if ($null -ne $parsed.Strings) {
                    foreach ($prop in $parsed.Strings.PSObject.Properties) {
                        $strMap[$prop.Name] = [string]$prop.Value
                    }
                }
                $helpArr = @()
                if ($null -ne $parsed.HelpSections -and $parsed.HelpSections.Count -gt 0) {
                    foreach ($hs in $parsed.HelpSections) {
                        $helpArr += @{ Title=[string]$hs.Title; Bullets=@($hs.Bullets | ForEach-Object { [string]$_ }) }
                    }
                }

                $script:AvailableLanguages[$code] = [PSCustomObject]@{
                    Code=$code; Name=$name; MatchCultures=$cultures; Strings=$strMap; HelpSections=$helpArr
                }
            } catch {}
        }
    }

    $chosenCode = "en"
    $req = if ([string]::IsNullOrWhiteSpace($RequestedLang)) { "Auto" } else { $RequestedLang.Trim() }
    if ($req.Equals("Auto", [System.StringComparison]::OrdinalIgnoreCase)) {
        $sysTwoLetter = [System.Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName.ToLowerInvariant()
        $matched = $null
        foreach ($entry in $script:AvailableLanguages.Values) {
            if ($entry.MatchCultures -contains $sysTwoLetter -or $entry.Code -eq $sysTwoLetter) {
                $matched = $entry.Code; break
            }
        }
        $chosenCode = if ($null -ne $matched) { $matched } else { "en" }
    } else {
        $reqLow = $req.ToLowerInvariant()
        if ($script:AvailableLanguages.Contains($reqLow)) { $chosenCode = $reqLow }
    }

    $script:ActiveLangCode = $chosenCode
    $script:LocStrings = @{}
    foreach ($k in $script:BuiltinEnStrings.Keys) { $script:LocStrings[$k] = $script:BuiltinEnStrings[$k] }
    if ($chosenCode -eq "sk") {
        foreach ($k in $script:BuiltinSkStrings.Keys) { $script:LocStrings[$k] = $script:BuiltinSkStrings[$k] }
    }
    $langObj = $script:AvailableLanguages[$chosenCode]
    if ($null -ne $langObj -and $null -ne $langObj.Strings) {
        foreach ($k in $langObj.Strings.Keys) { $script:LocStrings[$k] = $langObj.Strings[$k] }
    }

    if ($null -ne $langObj -and $null -ne $langObj.HelpSections -and $langObj.HelpSections.Count -gt 0) {
        $script:LocHelp = $langObj.HelpSections
    } elseif ($chosenCode -eq "sk") {
        $script:LocHelp = $script:BuiltinSkHelp
    } else {
        $script:LocHelp = $script:BuiltinEnHelp
    }
}

function Get-LocText {
    param([string]$Key, [Parameter(ValueFromRemainingArguments=$true)][object[]]$FmtArgs)
    $val = $null
    if ($null -ne $script:LocStrings -and $script:LocStrings.ContainsKey($Key)) {
        $val = [string]$script:LocStrings[$Key]
    } elseif ($script:BuiltinEnStrings.ContainsKey($Key)) {
        $val = [string]$script:BuiltinEnStrings[$Key]
    } else {
        $val = $Key
    }
    if ($null -ne $FmtArgs -and $FmtArgs.Count -gt 0) {
        if ($FmtArgs.Count -eq 1 -and $FmtArgs[0] -is [System.Array]) { $FmtArgs = $FmtArgs[0] }
        try { return [string]::Format($val, $FmtArgs) } catch { return $val }
    }
    return $val
}

# Pre-load saved language preference before creating any dialogs or GUI controls
if (Test-Path -LiteralPath $ConfigPath) {
    try {
        $preCfg = (Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8) | ConvertFrom-Json
        if ($null -ne $preCfg -and -not [string]::IsNullOrWhiteSpace([string]$preCfg.Language)) {
            $script:LanguageSetting = [string]$preCfg.Language
        }
    } catch {}
}
Initialize-Localization $script:LanguageSetting

# Safe single-instance check directly via running Windows processes
$currentPid = $PID
$otherProc = Get-CimInstance Win32_Process -Filter "Name = 'powershell.exe'" -ErrorAction SilentlyContinue | Where-Object {
    $_.ProcessId -ne $currentPid -and $_.CommandLine -like "*$ScriptName*"
} | Select-Object -First 1

if ($null -ne $otherProc) {
    $isOtherRunning = $false
    if (Test-Path -LiteralPath $IpcStatePath) {
        try {
            $st = (Get-Content -LiteralPath $IpcStatePath -Raw -Encoding UTF8) | ConvertFrom-Json
            if ($null -ne $st -and $st.IsRunning) { $isOtherRunning = $true }
        } catch {}
    }
    if ($isOtherRunning) {
        [System.Windows.Forms.MessageBox]::Show((Get-LocText "AlreadyRunningSortingMsg" $otherProc.ProcessId), (Get-LocText "AlreadyRunningSortingTitle"), "OK", "Information") | Out-Null
        return
    } else {
        $cleanInit = ""
        if (-not [string]::IsNullOrWhiteSpace($InitialFolder)) {
            $cleanInit = $InitialFolder.Trim().Trim('"')
            if ($cleanInit -match '^[A-Za-z]:$') { $cleanInit += '\' }
            try { Set-Content -LiteralPath $IpcReqPath -Value $cleanInit -Encoding UTF8 } catch {}
        }
        [System.Windows.Forms.MessageBox]::Show((Get-LocText "AlreadyRunningMsg" $otherProc.ProcessId), (Get-LocText "AlreadyRunningTitle"), "OK", "Information") | Out-Null
        return
    }
}

# ==============================================================================
# Windows Theme & System Colors Detection
# ==============================================================================
function Get-SystemThemeAndColors {
    $isDark = $false
    try {
        $regPersonalize = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
        $val = (Get-ItemProperty -Path $regPersonalize -Name "AppsUseLightTheme" -ErrorAction SilentlyContinue).AppsUseLightTheme
        if ($null -ne $val -and [int]$val -eq 0) { $isDark = $true }
    } catch {}

    $accentColor = [System.Drawing.Color]::FromArgb(0, 103, 192)
    try {
        $dwmReg = "HKCU:\Software\Microsoft\Windows\DWM"
        $rawAccent = (Get-ItemProperty -Path $dwmReg -Name "AccentColor" -ErrorAction SilentlyContinue).AccentColor
        if ($null -ne $rawAccent) {
            $r = $rawAccent -band 0xFF
            $g = ($rawAccent -shr 8) -band 0xFF
            $b = ($rawAccent -shr 16) -band 0xFF
            if ($r -gt 0 -or $g -gt 0 -or $b -gt 0) {
                $accentColor = [System.Drawing.Color]::FromArgb($r, $g, $b)
            }
        }
    } catch {}

    $lum = (0.299 * $accentColor.R + 0.587 * $accentColor.G + 0.114 * $accentColor.B) / 255.0
    $accentTextColor = if ($lum -gt 0.6) { [System.Drawing.Color]::FromArgb(24, 24, 27) } else { [System.Drawing.Color]::White }

    if ($isDark) {
        return @{
            IsDark          = $true
            WindowBg        = [System.Drawing.Color]::FromArgb(32, 32, 32)
            CardBg          = [System.Drawing.Color]::FromArgb(43, 43, 43)
            CardBorder      = [System.Drawing.Color]::FromArgb(60, 60, 60)
            InnerBg         = [System.Drawing.Color]::FromArgb(30, 30, 30)
            InnerBorder     = [System.Drawing.Color]::FromArgb(55, 55, 55)
            TextPrimary     = [System.Drawing.Color]::FromArgb(250, 250, 250)
            TextSecondary   = [System.Drawing.Color]::FromArgb(161, 161, 170)
            ButtonBg        = [System.Drawing.Color]::FromArgb(50, 50, 50)
            ButtonHover     = [System.Drawing.Color]::FromArgb(65, 65, 65)
            ButtonBorder    = [System.Drawing.Color]::FromArgb(70, 70, 70)
            Accent          = $accentColor
            AccentText      = $accentTextColor
            FilterBarBg     = [System.Drawing.Color]::Transparent
            FilterBarText   = [System.Drawing.Color]::FromArgb(110, 231, 183)
            FilterBarBorder = [System.Drawing.Color]::Transparent
            WarnBarBg       = [System.Drawing.Color]::FromArgb(60, 25, 25)
            WarnBarText     = [System.Drawing.Color]::FromArgb(254, 202, 202)
            WarnBarBorder   = [System.Drawing.Color]::FromArgb(153, 27, 27)
            MergedText      = [System.Drawing.Color]::FromArgb(251, 146, 60)
            DangerBg        = [System.Drawing.Color]::FromArgb(185, 28, 28)
            DangerText      = [System.Drawing.Color]::White
        }
    } else {
        return @{
            IsDark          = $false
            WindowBg        = [System.Drawing.Color]::FromArgb(243, 244, 246)
            CardBg          = [System.Drawing.Color]::White
            CardBorder      = [System.Drawing.Color]::FromArgb(229, 231, 235)
            InnerBg         = [System.Drawing.Color]::White
            InnerBorder     = [System.Drawing.Color]::FromArgb(209, 213, 219)
            TextPrimary     = [System.Drawing.Color]::FromArgb(24, 24, 27)
            TextSecondary   = [System.Drawing.Color]::FromArgb(113, 113, 122)
            ButtonBg        = [System.Drawing.Color]::FromArgb(244, 244, 245)
            ButtonHover     = [System.Drawing.Color]::FromArgb(228, 228, 231)
            ButtonBorder    = [System.Drawing.Color]::FromArgb(212, 212, 216)
            Accent          = $accentColor
            AccentText      = $accentTextColor
            FilterBarBg     = [System.Drawing.Color]::Transparent
            FilterBarText   = [System.Drawing.Color]::FromArgb(20, 83, 45)
            FilterBarBorder = [System.Drawing.Color]::Transparent
            WarnBarBg       = [System.Drawing.Color]::FromArgb(254, 242, 242)
            WarnBarText     = [System.Drawing.Color]::FromArgb(185, 28, 28)
            WarnBarBorder   = [System.Drawing.Color]::FromArgb(254, 202, 202)
            MergedText      = [System.Drawing.Color]::FromArgb(217, 84, 0)
            DangerBg        = [System.Drawing.Color]::FromArgb(220, 38, 38)
            DangerText      = [System.Drawing.Color]::White
        }
    }
}

$script:Theme = Get-SystemThemeAndColors

$StandardExtensions = @(".jpg", ".jpeg", ".png", ".bmp", ".tif", ".tiff", ".gif")
$RawExtensions      = @(".dng", ".cr2", ".cr3", ".nef", ".nrw", ".arw", ".sr2", ".orf", ".rw2", ".raf", ".pef", ".srw")
$WicExtensions      = @(".heic", ".heif", ".webp", ".avif") + $RawExtensions
$SupportedExtensions = $StandardExtensions + $WicExtensions

$InvCulture = [System.Globalization.CultureInfo]::InvariantCulture
$Ratio16x9  = 16.0 / 9.0

$CodecCatalog = @(
    [PSCustomObject]@{ Id="HEIF"; Name="HEIF Image Extensions"; PkgPattern="Microsoft.HEIFImageExtension";  StoreId="9PMMSR1CGPWG"; Exts=@(".heic",".heif",".avif"); Note=(Get-LocText "CodecNoteHEIF") }
    [PSCustomObject]@{ Id="HEVC"; Name="HEVC Video Extensions"; PkgPattern="Microsoft.HEVCVideoExtension*"; StoreId="9NMZLZ57R3T7"; Exts=@(".heic",".heif");        Note=(Get-LocText "CodecNoteHEVC") }
    [PSCustomObject]@{ Id="WEBP"; Name="WebP Image Extensions"; PkgPattern="Microsoft.WebpImageExtension";  StoreId="9PG2DK419DRG"; Exts=@(".webp");                Note=(Get-LocText "CodecNoteWEBP") }
    [PSCustomObject]@{ Id="AV1";  Name="AV1 Video Extension";   PkgPattern="Microsoft.AV1VideoExtension";   StoreId="9MVZQVXJBQ9V"; Exts=@(".avif");                Note=(Get-LocText "CodecNoteAV1") }
    [PSCustomObject]@{ Id="RAW";  Name="Raw Image Extension";   PkgPattern="Microsoft.RawImageExtension";   StoreId="9NCTDW2W1BH8"; Exts=$RawExtensions;            Note=(Get-LocText "CodecNoteRAW") }
)

function Get-DefaultRules {
    return @(
        [PSCustomObject]@{ Id="1_1";      Name=(Get-LocText "Rule1x1Name");      Op1=">=";   Val1=1.00;       Expr1="1.00"; Op2="<";    Val2=1.06;       Expr2="1.06"; Active=$true;  IsCustom=$false; TargetFolder=(Get-LocText "Rule1x1Folder") }
        [PSCustomObject]@{ Id="Standard"; Name=(Get-LocText "RuleUpTo16x9Name"); Op1=">=";   Val1=1.06;       Expr1="1.06"; Op2="<=";   Val2=$Ratio16x9; Expr2="16:9"; Active=$true;  IsCustom=$false; TargetFolder=(Get-LocText "RuleUpTo16x9Folder") }
        [PSCustomObject]@{ Id="Panorama"; Name=(Get-LocText "RulePanoramaName"); Op1=">";    Val1=$Ratio16x9; Expr1="16:9"; Op2="none"; Val2=999.0;      Expr2="";     Active=$true;  IsCustom=$false; TargetFolder=(Get-LocText "RulePanoramaFolder") }
        [PSCustomObject]@{ Id="All";      Name=(Get-LocText "RuleAllName");      Op1="none"; Val1=1.00;       Expr1="";     Op2="none"; Val2=999.0;      Expr2="";     Active=$false; IsCustom=$false; TargetFolder=(Get-LocText "RuleAllFolder") }
    )
}

$script:IsUpdatingUI = $false
$script:IsFormattingPath = $false
$script:IsRunning = $false
$script:CancelRequested = $false
$script:Rules = New-Object System.Collections.Generic.List[object]
$script:RuleRows = @()
$script:FolderPool = New-Object System.Collections.Generic.List[string]
$script:WindowIcon = $null
$script:LastAnomaliesText = ""
$script:MaxCheckedRatio = 3.0
$script:RatioTolerance = 0.005
$script:LastScannedKey = ""
$script:TypeCheckBoxes = @()
$script:UncheckedExtensions = New-Object System.Collections.Generic.HashSet[string]([System.StringComparer]::OrdinalIgnoreCase)
$script:ConfigLoaded = $false
$script:SavePending = $false
$script:SourcePathFull = ""
$script:TargetPathFull = ""
$script:UserPrefixRatioChecked = $true

# Background async scanning state
$script:ScanPowerShell = $null
$script:ScanAsyncResult = $null
$script:ScanSpinnerIdx  = 0
$script:SpinnerChars    = @("◐", "◓", "◑", "◒")

$script:SaveDelayTimer = New-Object System.Windows.Forms.Timer -Property @{ Interval = 2000 }
$script:SaveDelayTimer.Add_Tick({
    $script:SaveDelayTimer.Stop()
    if ($script:SavePending) {
        $script:SavePending = $false
        Save-Config
    }
})

function Request-DelayedSaveConfig {
    if (-not $script:ConfigLoaded -or $script:IsUpdatingUI -or $script:IsFormattingPath) { return }
    $script:SavePending = $true
    $script:SaveDelayTimer.Stop()
    $script:SaveDelayTimer.Start()
}

foreach ($dr in (Get-DefaultRules)) {
    [void]$script:Rules.Add($dr)
    [void]$script:FolderPool.Add($dr.TargetFolder)
}

function Format-ShortPath([string]$Path, [int]$MaxLen = 64) {
    if ([string]::IsNullOrWhiteSpace($Path) -or $Path.Length -le $MaxLen) { return $Path }
    $parts = $Path.Split('\')
    if ($parts.Count -ge 3) {
        $head = $parts[0] + '\' + $parts[1]
        $tail = $parts[$parts.Count - 1]
        for ($i = $parts.Count - 2; $i -ge 2; $i--) {
            $candTail = $parts[$i] + '\' + $tail
            if (($head.Length + 5 + $candTail.Length) -le $MaxLen) { $tail = $candTail } else { break }
        }
        $short = "$head\...\$tail"
        if ($short.Length -le $MaxLen) { return $short }
    }
    $half = [Math]::Max(8, [int](($MaxLen - 3) / 2))
    return ($Path.Substring(0, $half) + "..." + $Path.Substring($Path.Length - $half))
}

function Clear-ContainerTextSelection($Container) {
    foreach ($ctrl in $Container.Controls) {
        if ($ctrl -is [System.Windows.Forms.TextBoxBase]) {
            $ctrl.Select(0, 0)
        } elseif ($ctrl -is [System.Windows.Forms.ComboBox] -and $ctrl.DropDownStyle -eq [System.Windows.Forms.ComboBoxStyle]::DropDown) {
            $ctrl.SelectionStart = 0; $ctrl.SelectionLength = 0
        } elseif ($ctrl.HasChildren) {
            Clear-ContainerTextSelection $ctrl
        }
    }
}

function Clear-DialogTextSelection($FormControl, $FocusTarget) {
    if ($null -ne $FocusTarget) {
        $FormControl.ActiveControl = $FocusTarget
        $FocusTarget.Focus()
    }
    Clear-ContainerTextSelection $FormControl
}

function Save-AppState([bool]$Running) {
    try {
        $st = [ordered]@{ Pid = $PID; IsRunning = $Running } | ConvertTo-Json
        Set-Content -LiteralPath $IpcStatePath -Value $st -Encoding UTF8
    } catch {}
}

function Initialize-AppIcon {
    $bmp = New-Object System.Drawing.Bitmap(48, 48)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear([System.Drawing.Color]::Transparent)
    $b1 = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(43, 108, 176))
    $b2 = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(221, 107, 32))
    $pw = New-Object System.Drawing.Pen([System.Drawing.Color]::White, 2)
    $bs = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 235, 130))
    $bh = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 250, 240))
    $g.FillRectangle($b1, 4, 10, 32, 22); $g.DrawRectangle($pw, 4, 10, 32, 22)
    $g.FillRectangle($b2, 14, 16, 30, 24); $g.DrawRectangle($pw, 14, 16, 30, 24)
    $g.FillEllipse($bs, 33, 20, 6, 6)
    $pts = [System.Drawing.Point[]]@((New-Object System.Drawing.Point(16,38)),(New-Object System.Drawing.Point(24,26)),(New-Object System.Drawing.Point(31,34)),(New-Object System.Drawing.Point(36,29)),(New-Object System.Drawing.Point(42,38)))
    $g.FillPolygon($bh, $pts)
    $g.Dispose(); $b1.Dispose(); $b2.Dispose(); $pw.Dispose(); $bs.Dispose(); $bh.Dispose()
    $script:WindowIcon = [System.Drawing.Icon]::FromHandle($bmp.GetHicon())
    try {
        $ms = New-Object System.IO.MemoryStream
        $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png); $png = $ms.ToArray(); $ms.Dispose()
        $fs = [System.IO.File]::Open($IconPath, [System.IO.FileMode]::Create); $bw = New-Object System.IO.BinaryWriter($fs)
        $bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]1); $bw.Write([byte]48); $bw.Write([byte]48); $bw.Write([byte]0); $bw.Write([byte]0)
        $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$png.Length); $bw.Write([uint32]22); $bw.Write($png)
        $bw.Close(); $fs.Dispose()
    } catch {}
    $bmp.Dispose()
}

function Write-ErrorLog([string]$Message) {
    Add-Content -LiteralPath $LogPath -Value "[$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))] $Message" -Encoding UTF8
}

function Test-ValidFolderName([string]$Name) {
    if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
    $t = $Name.Trim()
    if ($t.Length -gt 80) { return $false }
    if ($t -eq "." -or $t -eq ".." -or $Name.EndsWith(" ") -or $Name.EndsWith(".")) { return $false }
    foreach ($c in [System.IO.Path]::GetInvalidFileNameChars()) { if ($Name.IndexOf($c) -ge 0) { return $false } }
    if ($Name -match '[\x00-\x1F]') { return $false }
    $res = @("CON","PRN","AUX","NUL","COM1","COM2","COM3","COM4","COM5","COM6","COM7","COM8","COM9","LPT1","LPT2","LPT3","LPT4","LPT5","LPT6","LPT7","LPT8","LPT9")
    return ($res -notcontains $t.ToUpperInvariant())
}

function Test-ValidDirectoryPath([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    $t = $Path.Trim()
    if ($t.Length -gt 248) { return $false }
    foreach ($c in [System.IO.Path]::GetInvalidPathChars()) { if ($t.IndexOf($c) -ge 0) { return $false } }
    if ($t -match '[*?<>|"\x00-\x1F]') { return $false }
    if ($t.Length -gt 2 -and $t.IndexOf(':', 2) -ge 0) { return $false }
    if (-not [System.IO.Path]::IsPathRooted($t)) { return $false }
    try { $null = [System.IO.Path]::GetFullPath($t); return $true } catch { return $false }
}

function Test-IsDriveRoot([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    try {
        $full = [System.IO.Path]::GetFullPath($Path.Trim()).TrimEnd('\')
        $root = [System.IO.Path]::GetPathRoot($full).TrimEnd('\')
        return ($full.Equals($root, [System.StringComparison]::OrdinalIgnoreCase))
    } catch { return $false }
}

function Get-UniqueFilePath([string]$TargetPath) {
    if (-not (Test-Path -LiteralPath $TargetPath)) { return $TargetPath }
    $dir = [System.IO.Path]::GetDirectoryName($TargetPath); $name = [System.IO.Path]::GetFileNameWithoutExtension($TargetPath); $ext = [System.IO.Path]::GetExtension($TargetPath)
    $i = 1; do { $c = Join-Path $dir ("{0}_{1}{2}" -f $name, $i, $ext); $i++ } while (Test-Path -LiteralPath $c)
    return $c
}

function Parse-AspectRatioInput([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text) -or $Text.Length -gt 20) { return $null }
    $clean = $Text.Trim().Replace(',', '.')
    if ($clean -match '^(\d+(?:\.\d+)?)\s*[:xX/]\s*(\d+(?:\.\d+)?)$') {
        $a = 0.0; $b = 0.0
        if ([double]::TryParse($Matches[1], [System.Globalization.NumberStyles]::Float, $InvCulture, [ref]$a) -and
            [double]::TryParse($Matches[2], [System.Globalization.NumberStyles]::Float, $InvCulture, [ref]$b) -and
            $a -gt 0 -and $b -gt 0 -and (-not [double]::IsNaN($a)) -and (-not [double]::IsNaN($b)) -and
            (-not [double]::IsInfinity($a)) -and (-not [double]::IsInfinity($b))) {
            $res = [Math]::Max($a, $b) / [Math]::Min($a, $b)
            if ($res -ge 1.0 -and $res -le 100.0) { return $res }
        }
        return $null
    }
    $v = 0.0
    if ([double]::TryParse($clean, [System.Globalization.NumberStyles]::Float, $InvCulture, [ref]$v) -and
        (-not [double]::IsNaN($v)) -and (-not [double]::IsInfinity($v)) -and $v -ge 1.0 -and $v -le 100.0) { return $v }
    return $null
}

function Format-Num([double]$V) { return $V.ToString("0.####", $InvCulture) }
function Format-RatioPrefix([double]$Ratio) { return ($Ratio.ToString("0.00", $InvCulture) + "_") }
function Split-RatioPrefix([string]$FileName) {
    if ($FileName -match '^(\d+\.\d{2}_)(.+)$') {
        return [PSCustomObject]@{ HasPrefix=$true; Prefix=$Matches[1]; RestName=$Matches[2] }
    }
    return [PSCustomObject]@{ HasPrefix=$false; Prefix=""; RestName=$FileName }
}

function Clone-Rule($R) {
    return [PSCustomObject]@{ Id=$R.Id; Name=$R.Name; Op1=$R.Op1; Val1=$R.Val1; Expr1=$R.Expr1; Op2=$R.Op2; Val2=$R.Val2; Expr2=$R.Expr2; Active=$R.Active; IsCustom=$R.IsCustom; TargetFolder=$R.TargetFolder }
}
function Test-IsAllRatiosRule($Rule) { return ($Rule.Op1 -eq "none" -and $Rule.Op2 -eq "none") }

function Format-RuleCondition($Rule) {
    if ($Rule.Op1 -eq "=") { return "= $(Format-Num $Rule.Val1)" }
    if (Test-IsAllRatiosRule $Rule) { return (Get-LocText "CondAllRatios") }
    $p = @()
    if ($Rule.Op1 -ne "none") { $p += "$($Rule.Op1) $(Format-Num $Rule.Val1)" }
    if ($Rule.Op2 -ne "none") { $p += "$($Rule.Op2) $(Format-Num $Rule.Val2)" }
    return ($p -join " $(Get-LocText 'CondAnd') ")
}

function Test-RuleMatch($Rule, [double]$Ratio, [switch]$ExactPoint, [switch]$IgnoreActive) {
    if (-not $IgnoreActive -and -not $Rule.Active) { return $false }
    if ($Rule.Op1 -eq "=") {
        $tol = if ($ExactPoint) { 1e-7 } else { [Math]::Max(0.0005, $script:RatioTolerance) }
        return ([Math]::Abs($Ratio - $Rule.Val1) -le $tol)
    }
    $tol = if ($IgnoreActive) { 1e-9 } else { [Math]::Max(1e-9, $script:RatioTolerance) }
    $ok1 = switch ($Rule.Op1) { ">=" { $Ratio -ge ($Rule.Val1 - $tol) } ">" { $Ratio -gt ($Rule.Val1 + $tol) } "none" { $true } default { $false } }
    if (-not $ok1) { return $false }
    $ok2 = switch ($Rule.Op2) { "<" { $Ratio -lt ($Rule.Val2 - $tol) } "<=" { $Ratio -le ($Rule.Val2 + $tol) } "none" { $true } default { $true } }
    return $ok2
}

function Sort-RulesList($List) {
    $sorted = $List | Sort-Object `
        @{ Expression = { if (Test-IsAllRatiosRule $_) { -1 } elseif ($_.Op1 -eq "=") { 0 } else { 1 } } }, `
        @{ Expression = { if ($_.Op1 -eq "none") { 1.0 } else { $_.Val1 } } }, `
        @{ Expression = { if ($_.Op1 -eq ">") { 1 } else { 0 } } }, `
        @{ Expression = { if ($_.Op2 -eq "none") { 9999.0 } else { $_.Val2 } } }
    $List.Clear()
    foreach ($s in $sorted) { [void]$List.Add($s) }
}

function Get-ImageDimensions([string]$FilePath, [string]$Ext) {
    $fs = $null; $img = $null
    try {
        $fs = [System.IO.File]::Open($FilePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        if ($StandardExtensions -contains $Ext) {
            $img = [System.Drawing.Image]::FromStream($fs, $false, $false)
            return @([double]$img.Width, [double]$img.Height)
        } else {
            $dec = [System.Windows.Media.Imaging.BitmapDecoder]::Create($fs, [System.Windows.Media.Imaging.BitmapCreateOptions]::DelayCreation, [System.Windows.Media.Imaging.BitmapCacheOption]::None)
            $fr = $dec.Frames[0]
            return @([double]$fr.PixelWidth, [double]$fr.PixelHeight)
        }
    } finally {
        if ($null -ne $img) { $img.Dispose() }
        if ($null -ne $fs)  { $fs.Dispose() }
    }
}

function Get-InstalledCodecsStatus {
    $installedPkgs = @(Get-AppxPackage -Name "Microsoft.*Extension*" -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
    $res = @()
    foreach ($c in $CodecCatalog) {
        $ok = @($installedPkgs | Where-Object { $_ -like $c.PkgPattern }).Count -gt 0
        $res += [PSCustomObject]@{ Codec=$c; Installed=$ok }
    }
    return $res
}

function Get-MissingCodecsForExts([string[]]$Exts) {
    $needed = @()
    foreach ($c in $CodecCatalog) {
        $hits = @($Exts | Where-Object { $c.Exts -contains $_ })
        if ($hits.Count -gt 0) { $needed += $c }
    }
    if ($needed.Count -eq 0) { return @() }
    $status = Get-InstalledCodecsStatus
    return @($status | Where-Object { (-not $_.Installed) -and ($needed -contains $_.Codec) } | ForEach-Object { $_.Codec })
}

function Get-RangeAnomalies($RuleList) {
    $ratioRules = @($RuleList | Where-Object { -not (Test-IsAllRatiosRule $_) })
    $gaps = New-Object System.Collections.Generic.List[object]
    $overlaps = New-Object System.Collections.Generic.List[object]
    $gapLimit = if ($script:MaxCheckedRatio -ge 999.0) { 999.0 } else { $script:MaxCheckedRatio }

    if ($ratioRules.Count -eq 0) {
        $gTxt = if ($gapLimit -ge 999.0) { Get-LocText "NoGapDefinedRule" } else { ">= 1 $(Get-LocText 'CondAnd') <= $(Format-Num $gapLimit)" }
        $gaps.Add([PSCustomObject]@{ Text=$gTxt; Min=1.0; Max=$gapLimit; IsPoint=$false })
        return [PSCustomObject]@{ Gaps=$gaps; Overlaps=$overlaps; HasAnomalies=$true }
    }

    $rawPts = New-Object System.Collections.Generic.List[double]
    [void]$rawPts.Add(1.0); [void]$rawPts.Add(999.0)
    if ($gapLimit -lt 999.0) { [void]$rawPts.Add($gapLimit) }
    foreach ($r in $ratioRules) {
        if ($r.Op1 -ne "none" -and $r.Val1 -ge 1.0) { [void]$rawPts.Add($r.Val1) }
        if ($r.Op2 -ne "none" -and $r.Val2 -lt 999.0) { [void]$rawPts.Add($r.Val2) }
    }
    $pts = New-Object System.Collections.Generic.List[double]
    foreach ($p in ($rawPts | Sort-Object)) {
        if ($pts.Count -eq 0 -or ([Math]::Abs($p - $pts[$pts.Count - 1]) -gt 1e-7)) { [void]$pts.Add($p) }
    }

    $segs = New-Object System.Collections.Generic.List[object]
    for ($i = 0; $i -lt $pts.Count; $i++) {
        $p = $pts[$i]
        if ($p -lt 999.0) {
            $m = @($ratioRules | Where-Object { Test-RuleMatch $_ $p -ExactPoint -IgnoreActive })
            $segs.Add([PSCustomObject]@{ IsPoint=$true; A=$p; B=$p; Count=$m.Count; Rules=$m })
        }
        if ($i -lt ($pts.Count - 1)) {
            $pNext = $pts[$i + 1]
            $mid = if ($pNext -ge 999.0) { $p + 1.0 } else { ($p + $pNext) / 2.0 }
            $m = @($ratioRules | Where-Object { $_.Op1 -ne "=" -and (Test-RuleMatch $_ $mid -IgnoreActive) })
            $segs.Add([PSCustomObject]@{ IsPoint=$false; A=$p; B=$pNext; Count=$m.Count; Rules=$m })
        }
    }

    $flushRun = {
        param($run, $isGap, $targetList)
        if ($run.Count -eq 0) { return }
        $first = $run[0]; $last = $run[$run.Count - 1]
        if ($run.Count -eq 1 -and $first.IsPoint) {
            $targetList.Add([PSCustomObject]@{ Text="= $(Format-Num $first.A)"; Min=$first.A; Max=$first.A; IsPoint=$true; Rules=$first.Rules })
        } else {
            $lOp = if ($first.IsPoint) { ">=" } else { ">" }
            $rOp = if ($last.B -ge 999.0) { "none" } elseif ($last.IsPoint) { "<=" } else { "<" }
            $txt = "$lOp $(Format-Num $first.A)"
            if ($rOp -ne "none") { $txt += " $(Get-LocText 'CondAnd') $rOp $(Format-Num $last.B)" }
            if (-not $isGap -and $first.Rules.Count -gt 0) { $txt += " [" + (($first.Rules | ForEach-Object { $_.Name }) -join " + ") + "]" }
            $targetList.Add([PSCustomObject]@{ Text=$txt; Min=$first.A; Max=$last.B; IsPoint=$false; Rules=$first.Rules })
        }
    }

    $gapRun = @(); $ovRun = @()
    foreach ($s in $segs) {
        $isGapSeg = ($s.Count -eq 0) -and ($s.A -lt ($gapLimit - 1e-7))
        if ($isGapSeg) {
            if ($ovRun.Count -gt 0) { & $flushRun $ovRun $false $overlaps; $ovRun = @() }
            $gapRun += $s
        } elseif ($s.Count -gt 1) {
            if ($gapRun.Count -gt 0) { & $flushRun $gapRun $true $gaps; $gapRun = @() }
            $sig = ($s.Rules | ForEach-Object { $_.Id }) -join "|"
            if ($ovRun.Count -gt 0 -and ((($ovRun[0].Rules | ForEach-Object { $_.Id }) -join "|") -ne $sig)) { & $flushRun $ovRun $false $overlaps; $ovRun = @() }
            $ovRun += $s
        } else {
            if ($gapRun.Count -gt 0) { & $flushRun $gapRun $true $gaps; $gapRun = @() }
            if ($ovRun.Count -gt 0) { & $flushRun $ovRun $false $overlaps; $ovRun = @() }
        }
    }
    if ($gapRun.Count -gt 0) { & $flushRun $gapRun $true $gaps }
    if ($ovRun.Count -gt 0)  { & $flushRun $ovRun $false $overlaps }
    return [PSCustomObject]@{ Gaps=$gaps; Overlaps=$overlaps; HasAnomalies=($gaps.Count -gt 0 -or $overlaps.Count -gt 0) }
}

function Flip-LowerToUpper([string]$Op1) { if ($Op1 -eq ">=") { return "<" } else { return "<=" } }
function Flip-UpperToLower([string]$Op2) { if ($Op2 -eq "<") { return ">=" } else { return ">" } }

function Try-AutoHealRules($BaseRules, $CandRule, $ReplaceRule = $null) {
    if (Test-IsAllRatiosRule $CandRule) { return $null }
    $copy = New-Object System.Collections.Generic.List[object]
    $candCopy = Clone-Rule $CandRule
    foreach ($r in $BaseRules) { if ($null -ne $ReplaceRule -and $r -eq $ReplaceRule) { continue }; [void]$copy.Add((Clone-Rule $r)) }
    [void]$copy.Add($candCopy)
    $changes = New-Object System.Collections.Generic.List[string]

    $others = @($copy | Where-Object { $_ -ne $candCopy -and (-not (Test-IsAllRatiosRule $_)) })
    foreach ($o in $others) {
        $anom = Get-RangeAnomalies @($candCopy, $o)
        if ($anom.Overlaps.Count -eq 0) { continue }

        if ($candCopy.Op1 -eq "=") {
            if ($o.Op1 -eq "=") { return $null }
            $v = $candCopy.Val1
            $extL = ($o.Op1 -eq "none" -or $o.Val1 -lt ($v - 1e-7)); $extR = ($o.Op2 -eq "none" -or $o.Val2 -gt ($v + 1e-7))
            if ($extL -and $extR) {
                $sp = Clone-Rule $o; $sp.Id="split_"+[guid]::NewGuid().ToString("N").Substring(0,6); $sp.Name="$($o.Name) (2)"
                $sp.Op1=">"; $sp.Val1=$v; $sp.Expr1=$candCopy.Expr1; $o.Op2="<"; $o.Val2=$v; $o.Expr2=$candCopy.Expr1
                [void]$copy.Add($sp); [void]$changes.Add((Get-LocText "HealSplit" $o.Name (Format-Num $v)))
            } elseif ($extL) { $o.Op2="<"; $o.Val2=$v; $o.Expr2=$candCopy.Expr1; [void]$changes.Add((Get-LocText "HealAdjusted" $o.Name (Format-RuleCondition $o))) }
            elseif ($extR)   { $o.Op1=">"; $o.Val1=$v; $o.Expr1=$candCopy.Expr1; [void]$changes.Add((Get-LocText "HealAdjusted" $o.Name (Format-RuleCondition $o))) }
            else { return $null }
        } else {
            if ($o.Op1 -eq "=") { return $null }
            $cMin = if ($candCopy.Op1 -eq "none") { 1.0 } else { $candCopy.Val1 }
            $cMax = if ($candCopy.Op2 -eq "none") { 999.0 } else { $candCopy.Val2 }
            $oMin = if ($o.Op1 -eq "none") { 1.0 } else { $o.Val1 }
            $oMax = if ($o.Op2 -eq "none") { 999.0 } else { $o.Val2 }
            $hasL = ($oMin -lt ($cMin - 1e-7)) -or (([Math]::Abs($oMin - $cMin) -le 1e-7) -and $o.Op1 -ne ">" -and $candCopy.Op1 -eq ">")
            $hasR = ($oMax -gt ($cMax + 1e-7)) -or (([Math]::Abs($oMax - $cMax) -le 1e-7) -and $o.Op2 -ne "<" -and $candCopy.Op2 -eq "<")
            if ($hasL -and $hasR) {
                $sp = Clone-Rule $o; $sp.Id="split_"+[guid]::NewGuid().ToString("N").Substring(0,6); $sp.Name="$($o.Name) (2)"
                $sp.Op1=Flip-UpperToLower $candCopy.Op2; $sp.Val1=$cMax; $sp.Expr1=$candCopy.Expr2
                $o.Op2=Flip-LowerToUpper $candCopy.Op1; $o.Val2=$cMin; $o.Expr2=$candCopy.Expr1
                [void]$copy.Add($sp); [void]$changes.Add((Get-LocText "HealSplitTwo" $o.Name))
            } elseif ($hasL) { $o.Op2=Flip-LowerToUpper $candCopy.Op1; $o.Val2=$cMin; $o.Expr2=$candCopy.Expr1; [void]$changes.Add((Get-LocText "HealAdjusted" $o.Name (Format-RuleCondition $o))) }
            elseif ($hasR)   { $o.Op1=Flip-UpperToLower $candCopy.Op2; $o.Val1=$cMax; $o.Expr1=$candCopy.Expr2; [void]$changes.Add((Get-LocText "HealAdjusted" $o.Name (Format-RuleCondition $o))) }
            else { return $null }
        }
    }

    $check = Get-RangeAnomalies $copy
    foreach ($g in $check.Gaps) {
        if ($candCopy.Op1 -ne "=" -and $candCopy.Op1 -ne "none" -and ([Math]::Abs($g.Max - $candCopy.Val1) -le 1e-7)) {
            $ln = $copy | Where-Object { $_ -ne $candCopy -and (-not (Test-IsAllRatiosRule $_)) -and $_.Op1 -ne "=" -and $_.Op2 -ne "none" -and ([Math]::Abs($_.Val2 - $g.Min) -le 1e-7) } | Select-Object -First 1
            if ($null -ne $ln) { $ln.Op2=Flip-LowerToUpper $candCopy.Op1; $ln.Val2=$candCopy.Val1; $ln.Expr2=$candCopy.Expr1; [void]$changes.Add((Get-LocText "HealAdjusted" $ln.Name (Format-RuleCondition $ln))) }
        }
        if ($candCopy.Op1 -ne "=" -and $candCopy.Op2 -ne "none" -and ([Math]::Abs($g.Min - $candCopy.Val2) -le 1e-7)) {
            $rn = $copy | Where-Object { $_ -ne $candCopy -and (-not (Test-IsAllRatiosRule $_)) -and $_.Op1 -ne "=" -and ([Math]::Abs($_.Val1 - $g.Max) -le 1e-7) } | Select-Object -First 1
            if ($null -ne $rn) { $rn.Op1=Flip-UpperToLower $candCopy.Op2; $rn.Val1=$candCopy.Val2; $rn.Expr1=$candCopy.Expr2; [void]$changes.Add((Get-LocText "HealAdjusted" $rn.Name (Format-RuleCondition $rn))) }
        }
    }

    if ((Get-RangeAnomalies $copy).HasAnomalies) { return $null }
    return [PSCustomObject]@{ Rules=$copy; Description=($changes -join "; ") }
}

# ==============================================================================
# Dialogs
# ==============================================================================
function Show-CodecsDialog($Owner, [array]$HighlightMissing = @(), [bool]$AskProceed = $false) {
    $statuses = Get-InstalledCodecsStatus
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "CodecsDlgTitle"); Size="660,375"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($dlg.Handle, 20, [ref]$useDark, 4) } catch {}

    $intro = if ($HighlightMissing.Count -gt 0) { Get-LocText "CodecsIntroMissing" } else { Get-LocText "CodecsIntroList" }
    $lbl = New-Object System.Windows.Forms.Label -Property @{ Text=$intro; Location="15,12"; Size="615,36"; ForeColor=$script:Theme.TextPrimary }
    $dlg.Controls.Add($lbl)

    $y = 56; $focusBtn = $null
    foreach ($st in $statuses) {
        $c = $st.Codec
        $isNeededMissing = ($HighlightMissing | Where-Object { $_.Id -eq $c.Id }).Count -gt 0
        $lblN = New-Object System.Windows.Forms.Label -Property @{ Text="$($c.Name)`n$($c.Note)"; Location="15,$y"; Size="360,36"; ForeColor=$script:Theme.TextPrimary }
        if ($isNeededMissing) { $lblN.Font = New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold); $lblN.ForeColor = [System.Drawing.Color]::FromArgb(239, 68, 68) }
        
        $lblS = New-Object System.Windows.Forms.Label -Property @{
            Text=$(if($st.Installed){ Get-LocText "CodecInstalled" }else{ Get-LocText "CodecMissing" })
            Location="380,$($y+6)"; Size="105,22"; TextAlign="MiddleCenter"; BorderStyle="None"; Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold)
            BackColor=[System.Drawing.Color]::Transparent
            ForeColor=$(if($st.Installed){$script:Theme.FilterBarText}else{$script:Theme.WarnBarText})
        }
        $btnStore = New-Object System.Windows.Forms.Button -Property @{
            Text="Microsoft Store"; Location="495,$($y+4)"; Size="135,26"; Tag=$c.StoreId; FlatStyle="Flat"
            BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary
        }
        $btnStore.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $btnStore.Add_Click({
            $sid = $this.Tag
            try { Start-Process "ms-windows-store://pdp/?ProductId=$sid" }
            catch { Start-Process "https://apps.microsoft.com/detail/$sid" }
        })
        $dlg.Controls.AddRange(@($lblN,$lblS,$btnStore))
        $y += 44
    }

    $script:CodecProceed = $false
    if ($AskProceed) {
        $bCont = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnContinueAnyway"); Location="345,290"; Size="140,34"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
        $bCont.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $bCont.Add_Click({ $script:CodecProceed=$true; $dlg.Close() })
        $bCan = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnCancel"); Location="495,290"; Size="135,34"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
        $bCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $dlg.Controls.AddRange(@($bCont,$bCan)); $dlg.CancelButton=$bCan; $focusBtn=$bCan
    } else {
        $bOk = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnClose"); Location="510,290"; Size="120,34"; DialogResult="OK"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText }
        $bOk.FlatAppearance.BorderSize = 0
        $dlg.Controls.Add($bOk); $dlg.AcceptButton=$bOk; $dlg.CancelButton=$bOk; $focusBtn=$bOk
    }
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $focusBtn })
    [void]$dlg.ShowDialog($Owner); $dlg.Dispose()
    return $script:CodecProceed
}

function Show-CreateSubfolderDialog($Owner, [string]$DriveRoot) {
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "DriveRootTitle"); Size="450,185"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($dlg.Handle, 20, [ref]$useDark, 4) } catch {}

    $lbl = New-Object System.Windows.Forms.Label -Property @{
        Text=(Get-LocText "DriveRootPrompt" $DriveRoot); Location="15,15"; Size="410,38"; ForeColor=$script:Theme.TextPrimary
    }
    $txt = New-Object System.Windows.Forms.TextBox -Property @{ Location="15,62"; Size="405,24"; MaxLength=80; Text=(Get-LocText "DriveRootDefaultName"); BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }

    $bOk = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnCreateAndUse"); Location="195,104"; Size="130,32"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText }
    $bOk.FlatAppearance.BorderSize = 0
    $bCan = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnCancel"); Location="333,104"; Size="87,32"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

    $script:SubRes = $null
    $bOk.Add_Click({
        $v = $txt.Text.Trim()
        if (-not (Test-ValidFolderName $v)) {
            [System.Windows.Forms.MessageBox]::Show((Get-LocText "InvalidFolderMsg"), (Get-LocText "InvalidFolderTitle"), "OK", "Warning"); return
        }
        $script:SubRes = $v; $dlg.DialogResult = "OK"; $dlg.Close()
    })
    $dlg.Controls.AddRange(@($lbl,$txt,$bOk,$bCan)); $dlg.AcceptButton=$bOk; $dlg.CancelButton=$bCan
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $bOk })
    $r = $dlg.ShowDialog($Owner); $dlg.Dispose()
    if ($r -eq [System.Windows.Forms.DialogResult]::OK) { return $script:SubRes }
    return $null
}

function Show-SettingsDialog($Owner) {
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "SettingsTitle"); Size="495,380"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($dlg.Handle, 20, [ref]$useDark, 4) } catch {}

    # Language dropdown
    $lblLang = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "SettingsLangLabel"); Location="15,18"; Size="225,22"; ForeColor=$script:Theme.TextPrimary }
    $cmbLang = New-Object System.Windows.Forms.ComboBox -Property @{ Location="245,15"; Size="225,24"; DropDownStyle="DropDownList"; DisplayMember="Display"; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    [void]$cmbLang.Items.Add([PSCustomObject]@{ Code="Auto"; Display=(Get-LocText "SettingsLangAuto") })
    $selLangIdx = 0; $idxCounter = 1
    foreach ($entry in $script:AvailableLanguages.Values) {
        [void]$cmbLang.Items.Add([PSCustomObject]@{ Code=$entry.Code; Display="$($entry.Name) ($($entry.Code))" })
        if ($script:LanguageSetting.Equals($entry.Code, [System.StringComparison]::OrdinalIgnoreCase)) { $selLangIdx = $idxCounter }
        $idxCounter++
    }
    $cmbLang.SelectedIndex = $selLangIdx
    $lblLangNote = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "SettingsLangRestartNote"); Location="15,43"; Size="455,18"; ForeColor=$script:Theme.TextSecondary; Font=New-Object System.Drawing.Font("Segoe UI",8) }

    # Max gap check limit
    $lbl1 = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "SettingsMaxGapLabel"); Location="15,74"; Size="225,22"; ForeColor=$script:Theme.TextPrimary }
    $txtLim = New-Object System.Windows.Forms.TextBox -Property @{ Location="245,71"; Size="115,24"; MaxLength=15; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    $chkNoLim = New-Object System.Windows.Forms.CheckBox -Property @{ Text=(Get-LocText "SettingsNoLimit"); Location="15,102"; Size="455,22"; ForeColor=$script:Theme.TextPrimary }
    if ($script:MaxCheckedRatio -ge 999.0) { $chkNoLim.Checked=$true; $txtLim.Enabled=$false; $txtLim.Text="3" }
    else { $txtLim.Text = Format-Num $script:MaxCheckedRatio }
    $chkNoLim.Add_CheckedChanged({ $txtLim.Enabled = (-not $chkNoLim.Checked) })
    $lblHint = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "SettingsGapHint"); Location="15,127"; Size="455,28"; ForeColor=$script:Theme.TextSecondary; Font=New-Object System.Drawing.Font("Segoe UI",8) }

    # Boundary tolerance + live 1000 px example
    $lblTol = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "SettingsTolLabel"); Location="15,164"; Size="225,22"; ForeColor=$script:Theme.TextPrimary }
    $txtTol = New-Object System.Windows.Forms.TextBox -Property @{ Location="245,161"; Size="115,24"; MaxLength=12; Text=(Format-Num $script:RatioTolerance); BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    $lblTolExample = New-Object System.Windows.Forms.Label -Property @{ Location="15,191"; Size="455,34"; ForeColor=$script:Theme.Accent; Font=New-Object System.Drawing.Font("Segoe UI",8,[System.Drawing.FontStyle]::Bold) }

    $updTolExample = {
        $cleanT = $txtTol.Text.Trim().Replace(',', '.')
        $tv = 0.0
        if ([double]::TryParse($cleanT, [System.Globalization.NumberStyles]::Float, $InvCulture, [ref]$tv) -and (-not [double]::IsNaN($tv)) -and (-not [double]::IsInfinity($tv)) -and $tv -ge 0.0 -and $tv -le 0.1) {
            $px169 = (1000.0 * $tv / ($Ratio16x9 * $Ratio16x9)).ToString("0.1", $InvCulture)
            $r43   = 4.0 / 3.0
            $px43  = (1000.0 * $tv / ($r43 * $r43)).ToString("0.1", $InvCulture)
            $px11  = (1000.0 * $tv).ToString("0.1", $InvCulture)
            $lblTolExample.Text = (Get-LocText "SettingsTolExample" (Format-Num $tv) $px169 $px43 $px11)
            $lblTolExample.ForeColor = $script:Theme.Accent
        } else {
            $lblTolExample.Text = (Get-LocText "SettingsTolInvalidPreview")
            $lblTolExample.ForeColor = [System.Drawing.Color]::FromArgb(239, 68, 68)
        }
    }
    $txtTol.Add_TextChanged($updTolExample)
    & $updTolExample

    $btnCodecs = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "SettingsCodecsBtn"); Location="15,236"; Size="310,32"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $btnCodecs.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $btnCodecs.Add_Click({ [void](Show-CodecsDialog $dlg @() $false) })

    $bOk = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnSave"); Location="275,292"; Size="95,32"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText }
    $bOk.FlatAppearance.BorderSize = 0
    $bCan = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnCancel"); Location="378,292"; Size="92,32"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $bOk.Add_Click({
        if ($chkNoLim.Checked) { $script:MaxCheckedRatio = 999.0 }
        else {
            $v = Parse-AspectRatioInput $txtLim.Text
            if ($null -eq $v -or $v -le 1.0 -or $v -gt 100.0) { [System.Windows.Forms.MessageBox]::Show((Get-LocText "InvalidGapValMsg"), (Get-LocText "InvalidValTitle"), "OK", "Warning"); return }
            $script:MaxCheckedRatio = $v
        }
        $cleanT = $txtTol.Text.Trim().Replace(',', '.')
        $tv = 0.0
        if (-not ([double]::TryParse($cleanT, [System.Globalization.NumberStyles]::Float, $InvCulture, [ref]$tv)) -or [double]::IsNaN($tv) -or [double]::IsInfinity($tv) -or $tv -lt 0.0 -or $tv -gt 0.1) {
            [System.Windows.Forms.MessageBox]::Show((Get-LocText "SettingsTolInvalid"), (Get-LocText "InvalidValTitle"), "OK", "Warning"); return
        }
        $script:RatioTolerance = $tv
        if ($null -ne $cmbLang.SelectedItem) { $script:LanguageSetting = [string]$cmbLang.SelectedItem.Code }
        Save-Config; Update-AnomalyBanner; $dlg.DialogResult="OK"; $dlg.Close()
    })
    $dlg.Controls.AddRange(@($lblLang,$cmbLang,$lblLangNote,$lbl1,$txtLim,$chkNoLim,$lblHint,$lblTol,$txtTol,$lblTolExample,$btnCodecs,$bOk,$bCan))
    $dlg.AcceptButton=$bOk; $dlg.CancelButton=$bCan
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $bOk })
    [void]$dlg.ShowDialog($Owner); $dlg.Dispose()
}

function Show-AnomalyPromptDialog($Owner, $AnomalyInfo, $HealResult) {
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "AnomalyPromptTitle"); Size="560,310"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($dlg.Handle, 20, [ref]$useDark, 4) } catch {}

    $msg = New-Object System.Text.StringBuilder
    [void]$msg.AppendLine((Get-LocText "AnomalyPromptIntro"))
    foreach ($o in $AnomalyInfo.Overlaps) { [void]$msg.AppendLine((Get-LocText "AnomalyOverlapLine" $o.Text)) }
    foreach ($g in $AnomalyInfo.Gaps)     { [void]$msg.AppendLine((Get-LocText "AnomalyGapLine" $g.Text)) }
    if ($null -ne $HealResult) { [void]$msg.AppendLine((Get-LocText "AnomalyHealProposal" $HealResult.Description)) }
    
    $txt = New-Object System.Windows.Forms.TextBox -Property @{
        Location="15,15"; Size="515,165"; Multiline=$true; ReadOnly=$true; ScrollBars="Vertical"; TabStop=$false
        BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary; Text=$msg.ToString()
    }
    $dlg.Controls.Add($txt)
    $xBtn = 15
    if ($null -ne $HealResult) {
        $bHeal = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnAutoAdjustNeighbor"); Location="$xBtn,195"; Size="200,38"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary; DialogResult="Yes" }
        $bHeal.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $dlg.Controls.Add($bHeal); $xBtn += 208
    }
    $bEdit = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnEditValueSign"); Location="$xBtn,195"; Size="175,38"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText; DialogResult="Retry" }
    $bEdit.FlatAppearance.BorderSize = 0
    $bKeep = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnKeepWithAnomaly"); Location="380,238"; Size="150,28"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextSecondary; DialogResult="Ignore" }
    $bKeep.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    if ($null -eq $HealResult) { $bEdit.Location="15,195"; $bKeep.Location="200,195"; $bKeep.Size="175,38" }
    $dlg.AcceptButton = $bEdit; $focusTarget = $bEdit
    $dlg.Controls.AddRange(@($bEdit,$bKeep)); $dlg.CancelButton=$bEdit
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $focusTarget })
    $res = $dlg.ShowDialog($Owner); $dlg.Dispose()
    switch ($res) { ([System.Windows.Forms.DialogResult]::Yes) { "Heal" } ([System.Windows.Forms.DialogResult]::Ignore) { "Keep" } default { "Edit" } }
}

function Show-DeleteRuleDialog($Owner, $RuleToDelete) {
    $leftCand = $null; $rightCand = $null; $leftOrig = $null; $rightOrig = $null
    if (-not (Test-IsAllRatiosRule $RuleToDelete)) {
        $rMin = if ($RuleToDelete.Op1 -eq "none") { 1.0 } else { $RuleToDelete.Val1 }
        $rMax = if ($RuleToDelete.Op1 -eq "=") { $RuleToDelete.Val1 } elseif ($RuleToDelete.Op2 -eq "none") { 999.0 } else { $RuleToDelete.Val2 }
        $leftOrig  = $script:Rules | Where-Object { $_ -ne $RuleToDelete -and (-not (Test-IsAllRatiosRule $_)) -and $_.Op1 -ne "=" -and $_.Op2 -ne "none" -and $_.Val2 -le ($rMin + 1e-7) } | Sort-Object Val2 -Descending | Select-Object -First 1
        $rightOrig = $script:Rules | Where-Object { $_ -ne $RuleToDelete -and (-not (Test-IsAllRatiosRule $_)) -and $_.Op1 -ne "=" -and $_.Val1 -ge ($rMax - 1e-7) } | Sort-Object Val1 | Select-Object -First 1
        if ($null -ne $leftOrig) {
            $leftCand = Clone-Rule $leftOrig
            if ($RuleToDelete.Op1 -eq "=") { if ($null -ne $rightOrig -and ([Math]::Abs($rightOrig.Val1 - $rMax) -le 1e-7)) { $leftCand.Op2="<="; $leftCand.Val2=$rMax; $leftCand.Expr2=$RuleToDelete.Expr1 } }
            else { $leftCand.Op2=$RuleToDelete.Op2; $leftCand.Val2=$RuleToDelete.Val2; $leftCand.Expr2=$RuleToDelete.Expr2 }
        }
        if ($null -ne $rightOrig) {
            $rightCand = Clone-Rule $rightOrig
            if ($RuleToDelete.Op1 -eq "=") { if ($null -ne $leftOrig -and ([Math]::Abs($leftOrig.Val2 - $rMin) -le 1e-7)) { $rightCand.Op1=">="; $rightCand.Val1=$rMin; $rightCand.Expr1=$RuleToDelete.Expr1 } }
            else { $rightCand.Op1=$RuleToDelete.Op1; $rightCand.Val1=$RuleToDelete.Val1; $rightCand.Expr1=$RuleToDelete.Expr1 }
        }
    }
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "DeleteRuleTitle" $RuleToDelete.Name); Size="520,255"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($dlg.Handle, 20, [ref]$useDark, 4) } catch {}

    $lbl = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "DeleteRulePrompt" $RuleToDelete.Name (Format-RuleCondition $RuleToDelete)); Location="15,15"; Size="480,45"; ForeColor=$script:Theme.TextPrimary }
    $dlg.Controls.Add($lbl); $y = 68; $script:DelChoice = "Cancel"
    if ($null -ne $leftCand) {
        $bL = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnExtendLower" $leftCand.Name (Format-RuleCondition $leftCand)); Location="15,$y"; Size="475,32"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
        $bL.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $bL.Add_Click({ $script:DelChoice="ExtendLeft"; $dlg.Close() }); $dlg.Controls.Add($bL); $y+=38
    }
    if ($null -ne $rightCand) {
        $bR = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnExtendHigher" $rightCand.Name (Format-RuleCondition $rightCand)); Location="15,$y"; Size="475,32"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
        $bR.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $bR.Add_Click({ $script:DelChoice="ExtendRight"; $dlg.Close() }); $dlg.Controls.Add($bR); $y+=38
    }
    $bGap = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnDeleteNoExtend"); Location="15,$y"; Size="280,32"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextSecondary }
    $bGap.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $bGap.Add_Click({ $script:DelChoice="DeleteOnly"; $dlg.Close() })
    $bCan = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnCancel"); Location="305,$y"; Size="185,32"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $dlg.Controls.AddRange(@($bGap,$bCan)); $dlg.CancelButton=$bCan; $dlg.ClientSize = New-Object System.Drawing.Size(505, ($y + 46))
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $bCan })
    [void]$dlg.ShowDialog($Owner); $dlg.Dispose()
    return [PSCustomObject]@{ Action=$script:DelChoice; LeftOrig=$leftOrig; LeftNew=$leftCand; RightOrig=$rightOrig; RightNew=$rightCand }
}

function Resolve-DialogRuleBounds([string]$O1Text, [string]$V1Text, [string]$O2Text, [string]$V2Text, $ExistingRule) {
    $noLimLabel = Get-LocText "OpNoLimit"
    $autoNoLim  = Get-LocText "AutoNoLimit"
    $op1 = if ($O1Text -eq $noLimLabel) { "none" } else { $O1Text }
    $op2 = if ($O1Text -eq "=" -or $O2Text -eq $noLimLabel) { "none" } else { $O2Text }
    $v1Empty = [string]::IsNullOrWhiteSpace($V1Text)
    $v2Empty = [string]::IsNullOrWhiteSpace($V2Text)

    if ($op1 -eq "=") {
        $v1 = Parse-AspectRatioInput $V1Text
        if ($null -eq $v1) { return [PSCustomObject]@{ Valid=$false; Error=(Get-LocText "ErrExactVal") } }
        return [PSCustomObject]@{ Valid=$true; Op1="="; Val1=$v1; Expr1=$V1Text.Trim(); Op2="none"; Val2=999.0; Expr2=""; Auto1=""; Auto2="" }
    }

    $val1 = if ($op1 -eq "none" -or $v1Empty) { $null } else { Parse-AspectRatioInput $V1Text }
    $val2 = if ($op2 -eq "none" -or $v2Empty) { $null } else { Parse-AspectRatioInput $V2Text }
    if ($op1 -ne "none" -and (-not $v1Empty) -and ($null -eq $val1)) { return [PSCustomObject]@{ Valid=$false; Error=(Get-LocText "ErrCond1") } }
    if ($op2 -ne "none" -and (-not $v2Empty) -and ($null -eq $val2)) { return [PSCustomObject]@{ Valid=$false; Error=(Get-LocText "ErrCond2") } }

    $otherRules = @($script:Rules | Where-Object { (-not (Test-IsAllRatiosRule $_)) -and ($null -eq $ExistingRule -or $_ -ne $ExistingRule) })
    $expr1 = $V1Text.Trim(); $expr2 = $V2Text.Trim(); $a1 = ""; $a2 = ""

    if ($op1 -ne "none" -and $v1Empty -and $op2 -ne "none" -and $v2Empty) {
        $op1 = "none"; $val1 = 1.0; $expr1 = ""; $a1 = $autoNoLim
        $op2 = "none"; $val2 = 999.0; $expr2 = ""; $a2 = $autoNoLim
    } else {
        if ($op1 -ne "none" -and $v1Empty) {
            $ceil = if ($null -ne $val2) { $val2 } else { 999.0 }
            $ln = $otherRules | Where-Object { $_.Op1 -ne "=" -and $_.Op2 -ne "none" -and $_.Val2 -le ($ceil + 1e-7) } | Sort-Object Val2 -Descending | Select-Object -First 1
            if ($null -ne $ln) {
                $op1 = Flip-UpperToLower $ln.Op2; $val1 = $ln.Val2
                $expr1 = if ($ln.Expr2) { $ln.Expr2 } else { Format-Num $ln.Val2 }
                $a1 = "auto: $op1 $(Format-Num $val1)"
            } else { $op1 = "none"; $val1 = 1.0; $expr1 = ""; $a1 = $autoNoLim }
        } elseif ($op1 -eq "none") { $val1 = 1.0; $expr1 = "" }

        if ($op2 -ne "none" -and $v2Empty) {
            $floor = if ($op1 -ne "none" -and $null -ne $val1) { $val1 } else { 1.0 }
            $rn = $otherRules | Where-Object { $_.Op1 -ne "=" -and $_.Op1 -ne "none" -and $_.Val1 -ge ($floor - 1e-7) } | Sort-Object Val1 | Select-Object -First 1
            if ($null -ne $rn) {
                $op2 = Flip-LowerToUpper $rn.Op1; $val2 = $rn.Val1
                $expr2 = if ($rn.Expr1) { $rn.Expr1 } else { Format-Num $rn.Val1 }
                $a2 = "auto: $op2 $(Format-Num $val2)"
            } else { $op2 = "none"; $val2 = 999.0; $expr2 = ""; $a2 = $autoNoLim }
        } elseif ($op2 -eq "none") { $val2 = 999.0; $expr2 = "" }
    }

    if ($op1 -ne "none" -and $op2 -ne "none" -and $val2 -le $val1) {
        return [PSCustomObject]@{ Valid=$false; Error=(Get-LocText "ErrUpperLower" (Format-Num $val2) (Format-Num $val1)) }
    }
    return [PSCustomObject]@{ Valid=$true; Op1=$op1; Val1=$val1; Expr1=$expr1; Op2=$op2; Val2=$val2; Expr2=$expr2; Auto1=$a1; Auto2=$a2 }
}

function Show-RuleDialog($Owner, $ExistingRule = $null) {
    $isEdit = ($null -ne $ExistingRule)
    $noLimLabel = Get-LocText "OpNoLimit"
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=$(if($isEdit){ Get-LocText "RuleDlgEditTitle" }else{ Get-LocText "RuleDlgNewTitle" }); Size="515,345"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($dlg.Handle, 20, [ref]$useDark, 4) } catch {}

    $lName = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "RuleNameLabel"); Location="15,18"; Size="120,22"; ForeColor=$script:Theme.TextPrimary }
    $txtName = New-Object System.Windows.Forms.TextBox -Property @{ Location="140,15"; Size="345,24"; MaxLength=60; Text=$(if($isEdit){$ExistingRule.Name}else{ Get-LocText "RuleDlgDefaultName" }); BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    $lHint = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "RuleHint"); Location="15,47"; Size="475,20"; ForeColor=$script:Theme.TextSecondary; Font=New-Object System.Drawing.Font("Segoe UI",8) }
    
    $lC1 = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "RuleCond1"); Location="15,78"; Size="120,22"; ForeColor=$script:Theme.TextPrimary }
    $cmbOp1 = New-Object System.Windows.Forms.ComboBox -Property @{ Location="140,75"; Size="95,24"; DropDownStyle="DropDownList"; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }; [void]$cmbOp1.Items.AddRange(@(">=", ">", "=", $noLimLabel))
    $txtV1 = New-Object System.Windows.Forms.TextBox -Property @{ Location="242,75"; Size="105,24"; MaxLength=20; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    $lblCalc1 = New-Object System.Windows.Forms.Label -Property @{ Location="354,78"; Size="135,22"; Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold); ForeColor=$script:Theme.Accent }
    
    $lC2 = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "RuleCond2"); Location="15,114"; Size="120,22"; ForeColor=$script:Theme.TextPrimary }
    $cmbOp2 = New-Object System.Windows.Forms.ComboBox -Property @{ Location="140,111"; Size="95,24"; DropDownStyle="DropDownList"; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }; [void]$cmbOp2.Items.AddRange(@("<", "<=", $noLimLabel))
    $txtV2 = New-Object System.Windows.Forms.TextBox -Property @{ Location="242,111"; Size="105,24"; MaxLength=20; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    $lblCalc2 = New-Object System.Windows.Forms.Label -Property @{ Location="354,114"; Size="135,22"; Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold); ForeColor=$script:Theme.Accent }

    if ($isEdit) {
        $cmbOp1.SelectedItem = if ($ExistingRule.Op1 -eq "none") { $noLimLabel } else { $ExistingRule.Op1 }
        $txtV1.Text = if ($ExistingRule.Op1 -eq "none") { "" } elseif (-not [string]::IsNullOrWhiteSpace($ExistingRule.Expr1)) { $ExistingRule.Expr1 } else { Format-Num $ExistingRule.Val1 }
        $cmbOp2.SelectedItem = if ($ExistingRule.Op2 -eq "none") { $noLimLabel } else { $ExistingRule.Op2 }
        $txtV2.Text = if ($ExistingRule.Op2 -eq "none") { "" } elseif (-not [string]::IsNullOrWhiteSpace($ExistingRule.Expr2)) { $ExistingRule.Expr2 } else { Format-Num $ExistingRule.Val2 }
    } else { $cmbOp1.SelectedItem=">"; $txtV1.Text="16:9"; $cmbOp2.SelectedItem="<="; $txtV2.Text="20:9" }

    $lblPreview = New-Object System.Windows.Forms.Label -Property @{ Location="15,148"; Size="470,44"; Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold) }
    $lDest = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "RuleTargetSubfolder"); Location="15,204"; Size="125,22"; ForeColor=$script:Theme.TextPrimary }
    $cmbDest = New-Object System.Windows.Forms.ComboBox -Property @{ Location="140,201"; Size="345,24"; MaxLength=80; DropDownStyle="DropDown"; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    foreach ($fp in $script:FolderPool) { [void]$cmbDest.Items.Add($fp) }

    if ($isEdit -and $script:FolderPool.IndexOf($ExistingRule.TargetFolder) -ge 0) {
        $cmbDest.SelectedIndex = $script:FolderPool.IndexOf($ExistingRule.TargetFolder)
    } elseif ($isEdit) {
        $cmbDest.Text = $ExistingRule.TargetFolder
    } else {
        $defaultFolderName = (($txtName.Text.Trim() -replace '[^\w\.\-]', '_') -replace '_+', '_').Trim('_')
        if ([string]::IsNullOrWhiteSpace($defaultFolderName)) { $defaultFolderName = (Get-LocText "RuleDlgDefaultFolder") }
        $cmbDest.Text = $defaultFolderName
    }

    if (-not $isEdit) {
        $txtName.Add_TextChanged({
            $cleanName = (($txtName.Text.Trim() -replace '[^\w\.\-]', '_') -replace '_+', '_').Trim('_')
            if (-not [string]::IsNullOrWhiteSpace($cleanName)) { $cmbDest.Text = $cleanName }
        })
    }

    $btnOk = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnSaveRule"); Location="270,256"; Size="120,34"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText }
    $btnOk.FlatAppearance.BorderSize = 0
    $btnCan = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnCancel"); Location="398,256"; Size="87,34"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $btnCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $dlg.Controls.AddRange(@($lName,$txtName,$lHint,$lC1,$cmbOp1,$txtV1,$lblCalc1,$lC2,$cmbOp2,$txtV2,$lblCalc2,$lblPreview,$lDest,$cmbDest,$btnOk,$btnCan))

    $script:RuleDlgOutcome = $null
    $updPrev = {
        $o1 = [string]$cmbOp1.SelectedItem; $o2 = [string]$cmbOp2.SelectedItem; $isEq = ($o1 -eq "=")
        $txtV1.Enabled = ($o1 -ne $noLimLabel); $cmbOp2.Enabled = (-not $isEq); $txtV2.Enabled = ((-not $isEq) -and ($o2 -ne $noLimLabel))

        $res = Resolve-DialogRuleBounds $o1 $txtV1.Text $o2 $txtV2.Text $ExistingRule
        $invalidWord = Get-LocText "RuleInvalidWord"
        if ($o1 -eq $noLimLabel) { $lblCalc1.Text="" }
        elseif (-not [string]::IsNullOrWhiteSpace($res.Auto1)) { $lblCalc1.Text=$res.Auto1; $lblCalc1.ForeColor=$script:Theme.Accent }
        else { $v1t = Parse-AspectRatioInput $txtV1.Text; $lblCalc1.Text = if($null -ne $v1t){"= $(Format-Num $v1t)"}else{$invalidWord}; $lblCalc1.ForeColor = if($null -ne $v1t){$script:Theme.Accent}else{[System.Drawing.Color]::FromArgb(239, 68, 68)} }

        if ($isEq -or $o2 -eq $noLimLabel) { $lblCalc2.Text="" }
        elseif (-not [string]::IsNullOrWhiteSpace($res.Auto2)) { $lblCalc2.Text=$res.Auto2; $lblCalc2.ForeColor=$script:Theme.Accent }
        else { $v2t = Parse-AspectRatioInput $txtV2.Text; $lblCalc2.Text = if($null -ne $v2t){"= $(Format-Num $v2t)"}else{$invalidWord}; $lblCalc2.ForeColor = if($null -ne $v2t){$script:Theme.Accent}else{[System.Drawing.Color]::FromArgb(239, 68, 68)} }

        if (-not $res.Valid) { $lblPreview.Text=$res.Error; $lblPreview.ForeColor=[System.Drawing.Color]::FromArgb(239, 68, 68); return }
        if ($res.Op1 -eq "=") { $lblPreview.Text=(Get-LocText "RulePrevExact" (Format-Num $res.Val1)); $lblPreview.ForeColor=$script:Theme.FilterBarText; return }
        if ($res.Op1 -eq "none" -and $res.Op2 -eq "none") {
            $lblPreview.Text=(Get-LocText "RulePrevAllWarn")
            $lblPreview.ForeColor=[System.Drawing.Color]::FromArgb(234, 88, 12); return
        }
        $rWord = Get-LocText "RatioLabel"
        $p1 = if ($res.Op1 -eq "none") { "" } else { "$rWord $($res.Op1) $(Format-Num $res.Val1)" }
        $p2 = if ($res.Op2 -eq "none") { "" } else { "$rWord $($res.Op2) $(Format-Num $res.Val2)" }
        $lblPreview.Text = (Get-LocText "RulePrevResult") + ((@($p1,$p2) | Where-Object {$_ -ne ""}) -join "  $(Get-LocText 'CondAndAlso')  "); $lblPreview.ForeColor=$script:Theme.FilterBarText
    }
    $cmbOp1.Add_SelectedIndexChanged($updPrev); $cmbOp2.Add_SelectedIndexChanged($updPrev); $txtV1.Add_TextChanged($updPrev); $txtV2.Add_TextChanged($updPrev); & $updPrev

    $btnOk.Add_Click({
        $rn = ($txtName.Text -replace '[\r\n\t]', ' ').Trim()
        if ([string]::IsNullOrWhiteSpace($rn)) { [System.Windows.Forms.MessageBox]::Show((Get-LocText "MissingNameMsg"), (Get-LocText "MissingNameTitle"), "OK", "Warning"); return }
        $destFolder = $cmbDest.Text.Trim()
        if (-not (Test-ValidFolderName $destFolder)) { [System.Windows.Forms.MessageBox]::Show((Get-LocText "InvalidSubfolderMsg" $destFolder), (Get-LocText "InvalidFolderTitle"), "OK", "Warning"); return }

        $res = Resolve-DialogRuleBounds ([string]$cmbOp1.SelectedItem) $txtV1.Text ([string]$cmbOp2.SelectedItem) $txtV2.Text $ExistingRule
        if (-not $res.Valid) { [System.Windows.Forms.MessageBox]::Show($res.Error, (Get-LocText "InvalidRangeTitle"), "OK", "Warning"); return }

        if (-not ($script:FolderPool | Where-Object { $_.Equals($destFolder, [System.StringComparison]::OrdinalIgnoreCase) })) {
            [void]$script:FolderPool.Add($destFolder)
        }

        $cand = [PSCustomObject]@{
            Id=$(if($isEdit){$ExistingRule.Id}else{"custom_"+[guid]::NewGuid().ToString("N").Substring(0,8)})
            Name=$rn; Op1=$res.Op1; Val1=$res.Val1; Expr1=$res.Expr1; Op2=$res.Op2; Val2=$res.Val2; Expr2=$res.Expr2
            Active=$(if($isEdit){$ExistingRule.Active}else{$true}); IsCustom=$(if($isEdit){$ExistingRule.IsCustom}else{$true}); TargetFolder=$destFolder
        }

        if (Test-IsAllRatiosRule $cand) {
            $otherActive = @($script:Rules | Where-Object { $_.Active -and (-not ($isEdit -and $_ -eq $ExistingRule)) })
            if ($cand.Active -and $otherActive.Count -gt 0) {
                $dConf = New-Object System.Windows.Forms.Form -Property @{
                    Text=(Get-LocText "AllRatiosConflictTitle"); Size="520,225"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
                    BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
                }
                try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($dConf.Handle, 20, [ref]$useDark, 4) } catch {}

                $lConf = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "AllRatiosConflictMsg"); Location="15,15"; Size="480,60"; ForeColor=$script:Theme.TextPrimary }
                $bAct = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnActivateDisableOthers"); Location="15,90"; Size="225,36"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText }
                $bAct.FlatAppearance.BorderSize = 0
                $bAct.Add_Click({ $dConf.DialogResult = [System.Windows.Forms.DialogResult]::Yes; $dConf.Close() })
                
                $bIna = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnSaveDisabled"); Location="250,90"; Size="240,36"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
                $bIna.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
                $bIna.Add_Click({ $dConf.DialogResult = [System.Windows.Forms.DialogResult]::No; $dConf.Close() })

                $bEd  = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnEditValueSign"); Location="15,136"; Size="475,32"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
                $bEd.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

                $dConf.Controls.AddRange(@($lConf,$bAct,$bIna,$bEd)); $dConf.CancelButton=$bEd
                $dConf.Add_Shown({ Clear-DialogTextSelection $dConf $bAct })
                $cRes = $dConf.ShowDialog($dlg); $dConf.Dispose()
                if ($cRes -eq [System.Windows.Forms.DialogResult]::Cancel) { return }
                if ($cRes -eq [System.Windows.Forms.DialogResult]::No) { $cand.Active = $false }
                else {
                    $newList = New-Object System.Collections.Generic.List[object]
                    foreach ($r in $script:Rules) { if ($isEdit -and $r -eq $ExistingRule) { continue }; $rc = Clone-Rule $r; $rc.Active = $false; [void]$newList.Add($rc) }
                    [void]$newList.Add($cand)
                    $script:RuleDlgOutcome = [PSCustomObject]@{ Mode="ReplaceAll"; Rules=$newList }
                    $dlg.DialogResult="OK"; $dlg.Close(); return
                }
            }
            $script:RuleDlgOutcome = [PSCustomObject]@{ Mode="Single"; Rule=$cand }
            $dlg.DialogResult="OK"; $dlg.Close(); return
        }

        $testList = New-Object System.Collections.Generic.List[object]
        foreach ($r in $script:Rules) { if (-not ($isEdit -and $r -eq $ExistingRule)) { [void]$testList.Add($r) } }
        [void]$testList.Add($cand)
        $anom = Get-RangeAnomalies $testList
        if ($anom.HasAnomalies) {
            $heal = Try-AutoHealRules $script:Rules $cand $(if($isEdit){$ExistingRule}else{$null})
            $choice = Show-AnomalyPromptDialog $dlg $anom $heal
            if ($choice -eq "Edit") { return }
            if ($choice -eq "Heal" -and $null -ne $heal) {
                $script:RuleDlgOutcome = [PSCustomObject]@{ Mode="ReplaceAll"; Rules=$heal.Rules }
                $dlg.DialogResult="OK"; $dlg.Close(); return
            }
        }

        $script:RuleDlgOutcome = [PSCustomObject]@{ Mode="Single"; Rule=$cand }
        $dlg.DialogResult="OK"; $dlg.Close()
    })
    $dlg.AcceptButton=$btnOk; $dlg.CancelButton=$btnCan
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $btnOk })
    $r = $dlg.ShowDialog($Owner); $dlg.Dispose()
    if ($r -eq [System.Windows.Forms.DialogResult]::OK) { return $script:RuleDlgOutcome }
    return $null
}

function Show-RenameDialog($Owner, [string]$CurrentName) {
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "RenameDlgTitle"); Size="380,155"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($dlg.Handle, 20, [ref]$useDark, 4) } catch {}

    $lbl = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "RenameDlgPrompt"); Location="15,14"; Size="340,22"; ForeColor=$script:Theme.TextPrimary }
    $txt = New-Object System.Windows.Forms.TextBox -Property @{ Text=$CurrentName; Location="15,42"; Size="335,24"; MaxLength=80; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    
    $b1 = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnRename"); Location="175,78"; Size="85,28"; DialogResult="OK"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText }
    $b1.FlatAppearance.BorderSize = 0
    $b2 = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnCancel"); Location="265,78"; Size="85,28"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $b2.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

    $dlg.Controls.AddRange(@($lbl,$txt,$b1,$b2)); $dlg.AcceptButton=$b1; $dlg.CancelButton=$b2
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $b1 })
    $r = $dlg.ShowDialog($Owner); $val = $txt.Text.Trim(); $dlg.Dispose()
    if ($r -eq [System.Windows.Forms.DialogResult]::OK) { return $val }
    return $null
}

function Show-DuplicateDialog($Owner, $DuplicateItems) {
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "DupDlgTitle" $DuplicateItems.Count); Size="700,440"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($dlg.Handle, 20, [ref]$useDark, 4) } catch {}

    $lbl = New-Object System.Windows.Forms.Label -Property @{ Location="15,15"; Size="655,42"; Text=(Get-LocText "DupDlgPrompt"); ForeColor=$script:Theme.TextPrimary }
    $txt = New-Object System.Windows.Forms.TextBox -Property @{
        Location="15,62"; Size="655,270"; Multiline=$true; ReadOnly=$true; ScrollBars="Both"; WordWrap=$false; TabStop=$false
        BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary
    }
    $txt.Text = ($DuplicateItems | ForEach-Object { "$($_.SourceName)  --->  $($_.TargetFolderName)\$($_.SourceName)  [$($_.Reason)]" }) -join "`r`n"
    
    $bRen = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnDupRename"); Location="15,348"; Size="170,36"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText; DialogResult="Yes" }
    $bRen.FlatAppearance.BorderSize = 0
    $bSkp = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnDupSkip"); Location="195,348"; Size="150,36"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary; DialogResult="No" }
    $bSkp.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $bOvr = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnDupOverwrite"); Location="355,348"; Size="150,36"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary; DialogResult="Retry" }
    $bOvr.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $bCan = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnCancelAction"); Location="540,348"; Size="130,36"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

    $dlg.Controls.AddRange(@($lbl,$txt,$bRen,$bSkp,$bOvr,$bCan)); $dlg.AcceptButton=$bRen; $dlg.CancelButton=$bCan
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $bRen })
    $res = $dlg.ShowDialog($Owner); $dlg.Dispose()
    switch ($res) { ([System.Windows.Forms.DialogResult]::Yes) { "Rename" } ([System.Windows.Forms.DialogResult]::No) { "Skip" } ([System.Windows.Forms.DialogResult]::Retry) { "Overwrite" } default { "Cancel" } }
}

function Show-ChangedPrefixDialog($Owner, $ChangedItems) {
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "ChangedPrefixTitle" $ChangedItems.Count); Size="700,440"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($dlg.Handle, 20, [ref]$useDark, 4) } catch {}

    $lbl = New-Object System.Windows.Forms.Label -Property @{
        Location="15,15"; Size="655,42"; Text=(Get-LocText "ChangedPrefixPrompt"); ForeColor=$script:Theme.TextPrimary
    }
    $txt = New-Object System.Windows.Forms.TextBox -Property @{
        Location="15,62"; Size="655,270"; Multiline=$true; ReadOnly=$true; ScrollBars="Both"; WordWrap=$false; TabStop=$false
        BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary
    }
    $txt.Text = ($ChangedItems | ForEach-Object {
        $note = Get-LocText "ChangedPrefixLineNote" $_.OldPrefix.TrimEnd('_') $_.NewPrefix.TrimEnd('_')
        "$($_.OldName)  --->  $($_.NewName)  [$note]"
    }) -join "`r`n"

    $bRep = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnReplacePrefix"); Location="15,348"; Size="215,36"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText; DialogResult="Yes" }
    $bRep.FlatAppearance.BorderSize = 0
    $bKeep = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnKeepOriginalNames"); Location="240,348"; Size="195,36"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary; DialogResult="No" }
    $bKeep.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $bCan = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnCancelAction"); Location="540,348"; Size="130,36"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

    $dlg.Controls.AddRange(@($lbl,$txt,$bRep,$bKeep,$bCan)); $dlg.AcceptButton=$bRep; $dlg.CancelButton=$bCan
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $bRep })
    $res = $dlg.ShowDialog($Owner); $dlg.Dispose()
    switch ($res) { ([System.Windows.Forms.DialogResult]::Yes) { "Replace" } ([System.Windows.Forms.DialogResult]::No) { "Keep" } default { "Cancel" } }
}

function Show-SummaryDialog($Owner, [string]$SummaryText, [int]$ErrorCount, [bool]$HasAnomaliesInRun, [string]$Title = "") {
    $dlgTitle = if (-not [string]::IsNullOrWhiteSpace($Title)) { $Title }
                elseif ($ErrorCount -gt 0) { Get-LocText "SumTitleErrors" }
                elseif ($HasAnomaliesInRun) { Get-LocText "SumTitleAnomalies" }
                else { Get-LocText "SumTitleOk" }

    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=$dlgTitle; Size="680,470"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($dlg.Handle, 20, [ref]$useDark, 4) } catch {}

    $txt = New-Object System.Windows.Forms.TextBox -Property @{
        Location="15,15"; Size="635,360"; Multiline=$true; ReadOnly=$true; ScrollBars="Both"; WordWrap=$false; TabStop=$false
        BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary; Text=$SummaryText
    }
    $dlg.Controls.Add($txt)

    if ($ErrorCount -gt 0 -and (Test-Path -LiteralPath $LogPath)) {
        $bLog = New-Object System.Windows.Forms.Button -Property @{
            Text=(Get-LocText "BtnOpenErrorLog"); Location="15,388"; Size="155,34"; FlatStyle="Flat"
            BackColor=$script:Theme.WarnBarBg; ForeColor=$script:Theme.WarnBarText
        }
        $bLog.FlatAppearance.BorderColor = $script:Theme.WarnBarBorder
        $bLog.Add_Click({ Start-Process notepad.exe -ArgumentList "`"$LogPath`"" })
        $dlg.Controls.Add($bLog)
    }

    $bOk = New-Object System.Windows.Forms.Button -Property @{
        Text=(Get-LocText "BtnOK"); Location="530,388"; Size="120,34"; DialogResult="OK"; FlatStyle="Flat"
        BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText
    }
    $bOk.FlatAppearance.BorderSize = 0
    $dlg.Controls.Add($bOk); $dlg.AcceptButton=$bOk; $dlg.CancelButton=$bOk
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $bOk })
    [void]$dlg.ShowDialog($Owner); $dlg.Dispose()
}

function Show-HelpDialog($Owner) {
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "HelpTitle"); Size="660,560"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($dlg.Handle, 20, [ref]$useDark, 4) } catch {}

    $rtb = New-Object System.Windows.Forms.RichTextBox -Property @{
        Location="15,15"; Size="615,445"; ReadOnly=$true; TabStop=$false; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary; BorderStyle="FixedSingle"
    }

    $hdrColor = if ($script:Theme.IsDark) { [System.Drawing.Color]::FromArgb(147, 197, 253) } else { [System.Drawing.Color]::FromArgb(0, 85, 170) }
    $txtColor = $script:Theme.TextPrimary

    $addHeader = {
        param([string]$title)
        $rtb.SelectionFont = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
        $rtb.SelectionColor = $hdrColor
        $rtb.SelectionBullet = $false
        $rtb.AppendText("$title`r`n")
    }

    $addBullet = {
        param([string]$text)
        $rtb.SelectionFont = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Regular)
        $rtb.SelectionColor = $txtColor
        $rtb.SelectionBullet = $true
        $rtb.AppendText("$text`r`n")
    }

    $addSpace = {
        $rtb.SelectionBullet = $false
        $rtb.AppendText("`r`n")
    }

    for ($sIdx = 0; $sIdx -lt $script:LocHelp.Count; $sIdx++) {
        $sec = $script:LocHelp[$sIdx]
        & $addHeader $sec.Title
        foreach ($b in $sec.Bullets) { & $addBullet $b }
        if ($sIdx -lt ($script:LocHelp.Count - 1)) { & $addSpace }
    }

    $bOk = New-Object System.Windows.Forms.Button -Property @{
        Text=(Get-LocText "BtnClose"); Location="510,470"; Size="120,34"; DialogResult="OK"; FlatStyle="Flat"
        BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText
    }
    $bOk.FlatAppearance.BorderSize = 0
    $dlg.Controls.AddRange(@($rtb, $bOk))
    $dlg.AcceptButton = $bOk; $dlg.CancelButton = $bOk
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $bOk })
    [void]$dlg.ShowDialog($Owner); $dlg.Dispose()
}
# ==============================================================================
# Main GUI (Windows 11 Fluent Cards + Independent RadioButton Groups)
# ==============================================================================
Initialize-AppIcon
Save-AppState $false

$form = New-Object System.Windows.Forms.Form -Property @{
    Text=(Get-LocText "AppTitle"); Size="1000,735"; StartPosition="CenterScreen"; FormBorderStyle="FixedSingle"; MaximizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
    BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
}
if ($null -ne $script:WindowIcon) { $form.Icon = $script:WindowIcon }
$toolTip = New-Object System.Windows.Forms.ToolTip

try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($form.Handle, 20, [ref]$useDark, 4) } catch {}

# --- Card 1 ---
$pnlCard1 = New-Object System.Windows.Forms.Panel -Property @{ Location="15,8"; Size="955,216"; BackColor=$script:Theme.CardBg }
$pnlCard1.Add_Paint({
    param($s, $e)
    $pen = New-Object System.Drawing.Pen($script:Theme.CardBorder, 1)
    $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1))
    $pen.Dispose()
})

$lblTitle1 = New-Object System.Windows.Forms.Label -Property @{
    Text=(Get-LocText "Card1Title"); Location="15,8"; Size="600,20"
    Font=New-Object System.Drawing.Font("Segoe UI",9.5,[System.Drawing.FontStyle]::Bold); ForeColor=$script:Theme.TextPrimary
}

$lblSource = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "LblSource"); Location="15,34"; Size="130,22"; ForeColor=$script:Theme.TextPrimary }
$txtSource = New-Object System.Windows.Forms.TextBox -Property @{ Location="150,32"; Size="528,24"; MaxLength=248; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }

$btnBrowseSource = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnBrowse"); Location="684,31"; Size="122,26"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
$btnBrowseSource.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

$btnScanContent = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnScan"); Location="812,31"; Size="128,26"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
$btnScanContent.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

# 3 radio buttons for target mode in their own panel (independent of Operation Mode)
$lblTargetMode = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "LblTargetMode"); Location="15,62"; Size="130,22"; ForeColor=$script:Theme.TextPrimary; Font=New-Object System.Drawing.Font("Segoe UI",9,[System.Drawing.FontStyle]::Bold) }
$pnlTargetModeGroup = New-Object System.Windows.Forms.Panel -Property @{ Location="150,58"; Size="580,26"; BackColor=$script:Theme.CardBg }
$rdoDestWork    = New-Object System.Windows.Forms.RadioButton -Property @{ Text=(Get-LocText "RdoDestWork"); Location="0,2"; Size="175,22"; Checked=$true; ForeColor=$script:Theme.TextPrimary }
$rdoDestEachSub = New-Object System.Windows.Forms.RadioButton -Property @{ Text=(Get-LocText "RdoDestEachSub"); Location="180,2"; Size="215,22"; ForeColor=$script:Theme.TextPrimary }
$rdoDestCustom  = New-Object System.Windows.Forms.RadioButton -Property @{ Text=(Get-LocText "RdoDestCustom"); Location="400,2"; Size="175,22"; ForeColor=$script:Theme.TextPrimary }
$pnlTargetModeGroup.Controls.AddRange(@($rdoDestWork,$rdoDestEachSub,$rdoDestCustom))

$chkSubfolders = New-Object System.Windows.Forms.CheckBox -Property @{ Text=(Get-LocText "ChkSubfolders"); Location="735,60"; Size="205,22"; ForeColor=$script:Theme.TextPrimary }

$lblTarget = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "LblTarget"); Location="15,89"; Size="130,22"; ForeColor=$script:Theme.TextSecondary }
$txtTarget = New-Object System.Windows.Forms.TextBox -Property @{ Location="150,87"; Size="410,24"; MaxLength=248; Enabled=$false; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
$btnBrowseTarget = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnBrowse"); Location="566,86"; Size="112,26"; Enabled=$false; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
$btnBrowseTarget.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

$chkNoSubfolders = New-Object System.Windows.Forms.CheckBox -Property @{
    Text=(Get-LocText "ChkNoSubfolders"); Location="688,88"; Size="255,22"; Enabled=$false; ForeColor=$script:Theme.TextPrimary
}

# 3 radio buttons for operation mode + aspect ratio prefix checkbox
$lblMode = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "LblMode"); Location="15,119"; Size="130,22"; Font=New-Object System.Drawing.Font("Segoe UI",9,[System.Drawing.FontStyle]::Bold); ForeColor=$script:Theme.TextPrimary }
$pnlOpModeGroup = New-Object System.Windows.Forms.Panel -Property @{ Location="150,115"; Size="545,28"; BackColor=$script:Theme.CardBg }
$rdoCopy       = New-Object System.Windows.Forms.RadioButton -Property @{ Text=(Get-LocText "RdoCopy"); Location="0,2"; Size="180,24"; Checked=$true; ForeColor=$script:Theme.TextPrimary }
$rdoMove       = New-Object System.Windows.Forms.RadioButton -Property @{ Text=(Get-LocText "RdoMove"); Location="184,2"; Size="148,24"; ForeColor=$script:Theme.TextPrimary }
$rdoRenameOnly = New-Object System.Windows.Forms.RadioButton -Property @{ Text=(Get-LocText "RdoRenameOnly"); Location="336,2"; Size="205,24"; ForeColor=$script:Theme.TextPrimary }
$pnlOpModeGroup.Controls.AddRange(@($rdoCopy,$rdoMove,$rdoRenameOnly))

$chkPrefixRatio = New-Object System.Windows.Forms.CheckBox -Property @{ Text=(Get-LocText "ChkPrefixRatio"); Location="700,117"; Size="245,24"; Checked=$true; ForeColor=$script:Theme.TextPrimary }
$toolTip.SetToolTip($chkPrefixRatio, (Get-LocText "ChkPrefixTooltip"))

$lblTypes = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "LblTypes"); Location="15,148"; Size="130,22"; ForeColor=$script:Theme.TextPrimary }
$flpFileTypes = New-Object System.Windows.Forms.FlowLayoutPanel -Property @{
    Location="150,145"; Size="790,56"; AutoScroll=$true; BorderStyle="FixedSingle"
    BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary
}

$pnlCard1.Controls.AddRange(@($lblTitle1,$lblSource,$txtSource,$btnBrowseSource,$btnScanContent,$lblTargetMode,$pnlTargetModeGroup,$chkSubfolders,$lblTarget,$txtTarget,$btnBrowseTarget,$chkNoSubfolders,$lblMode,$pnlOpModeGroup,$chkPrefixRatio,$lblTypes,$flpFileTypes))
$form.Controls.Add($pnlCard1)

# --- Card 2 ---
$pnlCard2 = New-Object System.Windows.Forms.Panel -Property @{ Location="15,230"; Size="955,334"; BackColor=$script:Theme.CardBg }
$pnlCard2.Add_Paint({
    param($s, $e)
    $pen = New-Object System.Drawing.Pen($script:Theme.CardBorder, 1)
    $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1))
    $pen.Dispose()
})

$lblTitle2 = New-Object System.Windows.Forms.Label -Property @{
    Text=(Get-LocText "Card2Title"); Location="15,8"; Size="600,20"
    Font=New-Object System.Drawing.Font("Segoe UI",9.5,[System.Drawing.FontStyle]::Bold); ForeColor=$script:Theme.TextPrimary
}

foreach ($h in @(
    @{T=(Get-LocText "ColActive");    X=12;  W=30},
    @{T=(Get-LocText "ColRule");      X=44;  W=235},
    @{T=(Get-LocText "ColTargetSub"); X=288; W=155},
    @{T=(Get-LocText "ColStatus");    X=450; W=85},
    @{T=(Get-LocText "ColAction");    X=544; W=65}
)) {
    $pnlCard2.Controls.Add((New-Object System.Windows.Forms.Label -Property @{
        Text=$h.T; Location="$($h.X),28"; Size="$($h.W),18"
        Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold); ForeColor=$script:Theme.TextSecondary
    }))
}

$pnlRules = New-Object System.Windows.Forms.Panel -Property @{ Location="10,48"; Size="622,204"; AutoScroll=$true; BorderStyle="FixedSingle"; BackColor=$script:Theme.InnerBg }
$btnAddRule = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnAddRule"); Location="10,258"; Size="240,28"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
$btnAddRule.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

$lblAnomalyBanner = New-Object System.Windows.Forms.Label -Property @{
    Location="10,290"; Size="933,20"; TextAlign="MiddleLeft"; Padding="8,0,8,0"; BorderStyle="FixedSingle"
    Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold); Cursor="Hand"; Visible=$false
    BackColor=$script:Theme.WarnBarBg; ForeColor=$script:Theme.WarnBarText
}
$lblAnomalyBanner.Add_Click({
    if (-not [string]::IsNullOrWhiteSpace($script:LastAnomaliesText)) {
        [System.Windows.Forms.MessageBox]::Show($script:LastAnomaliesText, (Get-LocText "AnomalyDetailTitle"), "OK", "Warning")
    }
})

$lblFilterStatusBanner = New-Object System.Windows.Forms.Label -Property @{
    Location="10,292"; Size="933,32"; TextAlign="MiddleLeft"; Padding="8,0,8,0"; BorderStyle="None"
    Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold)
    BackColor=[System.Drawing.Color]::Transparent; ForeColor=$script:Theme.FilterBarText
}

$lblPoolTitle = New-Object System.Windows.Forms.Label -Property @{
    Text=(Get-LocText "LblPoolTitle"); Location="645,28"; Size="298,18"
    Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold); ForeColor=$script:Theme.TextSecondary
}

$lstFolders = New-Object System.Windows.Forms.ListBox -Property @{
    Location="645,48"; Size="298,204"; IntegralHeight=$false; DrawMode="OwnerDrawFixed"; ItemHeight=22
    BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary; BorderStyle="FixedSingle"
}
$lstFolders.Add_DrawItem({
    param($s, $e)
    if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }
    $it = $s.Items[$e.Index]
    $isSel = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -ne 0)
    $bgCol = if ($isSel) {
        if ($script:Theme.IsDark) { [System.Drawing.Color]::FromArgb(60, 60, 60) } else { [System.Drawing.Color]::FromArgb(220, 235, 252) }
    } else { $s.BackColor }
    $bg = New-Object System.Drawing.SolidBrush($bgCol)
    $e.Graphics.FillRectangle($bg, $e.Bounds); $bg.Dispose()

    $col = if ($it.Count -ge 2) { $script:Theme.MergedText } else { $script:Theme.TextPrimary }
    $tb = New-Object System.Drawing.SolidBrush($col)
    $fb = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
    $e.Graphics.DrawString($it.Name, $fb, $tb, ($e.Bounds.X + 4), ($e.Bounds.Y + 2))
    $tb.Dispose(); $fb.Dispose(); $e.DrawFocusRectangle()
})

$txtNewFolder = New-Object System.Windows.Forms.TextBox -Property @{ Location="645,194"; Size="200,24"; MaxLength=80; Visible=$false; Enabled=$false }
$btnAddFolder = New-Object System.Windows.Forms.Button -Property @{ Text="+"; Location="851,193"; Size="92,26"; Visible=$false; Enabled=$false }

$btnRenameFolder = New-Object System.Windows.Forms.Button -Property @{
    Text=(Get-LocText "BtnRenameFolder"); Location="645,258"; Size="298,28"; FlatStyle="Flat"; Enabled=$false
    BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary
}
$btnRenameFolder.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
$btnDeleteFolder = New-Object System.Windows.Forms.Button -Property @{ Text="X"; Location="798,226"; Size="145,28"; Visible=$false; Enabled=$false }

$pnlCard2.Controls.AddRange(@($lblTitle2,$pnlRules,$btnAddRule,$lblAnomalyBanner,$lblFilterStatusBanner,$lblPoolTitle,$lstFolders,$txtNewFolder,$btnAddFolder,$btnRenameFolder,$btnDeleteFolder))
$form.Controls.Add($pnlCard2)

# --- Bottom Bar ---
$btnReset = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnReset"); Location="15,574"; Size="138,38"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
$btnReset.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

$btnSettings = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnSettings"); Location="160,574"; Size="100,38"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
$btnSettings.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

$btnContext = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnAddContext"); Location="267,574"; Size="168,38"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
$btnContext.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

$btnUndo = New-Object System.Windows.Forms.Button -Property @{
    Text=(Get-LocText "BtnUndo"); Location="442,574"; Size="92,38"; FlatStyle="Flat"; Enabled=$false
    BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary
}
$btnUndo.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
$toolTip.SetToolTip($btnUndo, (Get-LocText "TipUndo"))

$btnAction = New-Object System.Windows.Forms.Button -Property @{
    Text=(Get-LocText "BtnStartSort"); Location="645,574"; Size="265,38"; FlatStyle="Flat"
    Font=New-Object System.Drawing.Font("Segoe UI",10,[System.Drawing.FontStyle]::Bold)
    BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText
}
$btnAction.FlatAppearance.BorderSize = 0

$btnHelp = New-Object System.Windows.Forms.Button -Property @{
    Text="?"; Location="918,574"; Size="52,38"; FlatStyle="Flat"
    Font=New-Object System.Drawing.Font("Segoe UI",11,[System.Drawing.FontStyle]::Bold)
    BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary
}
$btnHelp.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
$toolTip.SetToolTip($btnHelp, (Get-LocText "TipHelp"))

$progressBar = New-Object System.Windows.Forms.ProgressBar -Property @{ Location="15,622"; Size="955,16"; Style="Continuous" }
$lblStatus = New-Object System.Windows.Forms.Label -Property @{
    Text=(Get-LocText "StatusReady"); Location="15,644"; Size="955,22"; AutoEllipsis=$true
    ForeColor=$script:Theme.TextSecondary
}

$form.Controls.AddRange(@($btnReset,$btnSettings,$btnContext,$btnUndo,$btnAction,$btnHelp,$progressBar,$lblStatus))

# ==============================================================================
# Path Management & Background Async Folder Scanning with Spinner Animation
# ==============================================================================
function Get-CurrentSourcePath {
    if ($txtSource.Focused) { return $txtSource.Text.Trim() }
    return $script:SourcePathFull
}

function Get-CurrentTargetPath {
    if ($rdoRenameOnly.Checked) { return (Get-CurrentSourcePath) }
    if ($rdoDestWork.Checked) { return (Get-CurrentSourcePath) }
    if ($rdoDestEachSub.Checked) { return (Get-LocText "TargetEachSubDisplay") }
    if ($txtTarget.Focused) { return $txtTarget.Text.Trim() }
    return $script:TargetPathFull
}

function Set-PathBoxDisplay([string]$FullPath, [bool]$IsSource) {
    $clean = if ($null -eq $FullPath) { "" } else { $FullPath.Trim() }
    $script:IsFormattingPath = $true
    try {
        if ($IsSource) {
            $script:SourcePathFull = $clean
            $txtSource.Text = if ($txtSource.Focused) { $clean } else { Format-ShortPath $clean 66 }
            $toolTip.SetToolTip($txtSource, $clean)
        } else {
            $script:TargetPathFull = $clean
            $txtTarget.Text = if ($txtTarget.Focused) { $clean } else { Format-ShortPath $clean 50 }
            $toolTip.SetToolTip($txtTarget, $clean)
        }
    } finally { $script:IsFormattingPath = $false }
}

function Update-UndoButton {
    if ([string]::IsNullOrWhiteSpace($script:UndoPath)) { $script:UndoPath = Join-Path $ScriptDir "last_action.json" }
    $hasUndo = $false
    if (Test-Path -LiteralPath $script:UndoPath) {
        try {
            $rawUndo = Get-Content -LiteralPath $script:UndoPath -Raw -Encoding UTF8
            if (-not [string]::IsNullOrWhiteSpace($rawUndo)) {
                $u = $rawUndo | ConvertFrom-Json
                $opsCnt = if ($null -ne $u.Operations) { @($u.Operations).Count } else { 0 }
                $dirCnt = if ($null -ne $u.CreatedFolders) { @($u.CreatedFolders).Count } else { 0 }
                if ($null -ne $u -and ($opsCnt -gt 0 -or $dirCnt -gt 0)) { $hasUndo = $true }
            }
        } catch {
            Write-ErrorLog "Failed to read Undo history ('$($script:UndoPath)'): $($_.Exception.Message)"
        }
    }
    $btnUndo.Enabled = ($hasUndo -and (-not $script:IsRunning))
}

function Update-RenameButtonState {
    if ($script:IsRunning -or $rdoRenameOnly.Checked -or ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked) -or $rdoDestEachSub.Checked) {
        $btnRenameFolder.Enabled = $false
        return
    }
    if ($null -eq $lstFolders.SelectedItem) {
        $btnRenameFolder.Enabled = $false
        $toolTip.SetToolTip($btnRenameFolder, (Get-LocText "TipSelectFolderFirst"))
        return
    }
    $selName = $lstFolders.SelectedItem.Name
    $tRoot = Get-CurrentTargetPath
    if (-not [string]::IsNullOrWhiteSpace($tRoot) -and (-not $rdoDestEachSub.Checked) -and [System.IO.Directory]::Exists((Join-Path $tRoot $selName))) {
        $btnRenameFolder.Enabled = $false
        $toolTip.SetToolTip($btnRenameFolder, (Get-LocText "TipExistingFolderNoRename"))
        return
    }
    $btnRenameFolder.Enabled = $true
    $toolTip.SetToolTip($btnRenameFolder, (Get-LocText "TipRenamePlannedFolder"))
}

function Get-SkipTargetPaths([string]$TargetRoot) {
    if ($rdoRenameOnly.Checked) { return @() }
    if ([string]::IsNullOrWhiteSpace($TargetRoot)) { return @() }
    if ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked) {
        return @(($TargetRoot.TrimEnd('\') + '\').ToLowerInvariant())
    }
    $activeRules = @($script:Rules | Where-Object { $_.Active })
    if ($activeRules.Count -eq 0) { return @() }
    if ($rdoDestEachSub.Checked) {
        return @($activeRules | ForEach-Object { $_.TargetFolder.Trim().ToLowerInvariant() } | Select-Object -Unique)
    }
    return @($activeRules | ForEach-Object { ((Join-Path $TargetRoot $_.TargetFolder.Trim()).TrimEnd('\') + '\').ToLowerInvariant() } | Select-Object -Unique)
}

$scanAnimTimer = New-Object System.Windows.Forms.Timer -Property @{ Interval = 120 }
$scanAnimTimer.Add_Tick({
    if ($null -ne $script:ScanAsyncResult) {
        $script:ScanSpinnerIdx = ($script:ScanSpinnerIdx + 1) % $script:SpinnerChars.Count
        $icon = $script:SpinnerChars[$script:ScanSpinnerIdx]
        $lblStatus.Text = (Get-LocText "ScanSpinnerTick" $icon)

        if ($script:ScanAsyncResult.IsCompleted) {
            $scanAnimTimer.Stop()
            $progressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Continuous
            $progressBar.Value = 0

            $results = $null
            try {
                $results = $script:ScanPowerShell.EndInvoke($script:ScanAsyncResult)
            } catch {
                Write-ErrorLog "Async scan error: $($_.Exception.Message)"
            } finally {
                $script:ScanPowerShell.Dispose()
                $script:ScanPowerShell = $null
                $script:ScanAsyncResult = $null
            }

            $flpFileTypes.Controls.Clear()
            $script:TypeCheckBoxes = @()

            if ($null -ne $results -and $results.Count -gt 0) {
                $extCounts = $results[0]
                $total = 0
                foreach ($ext in ($extCounts.Keys | Sort-Object)) {
                    $cnt = $extCounts[$ext]; $total += $cnt
                    $isChk = (-not $script:UncheckedExtensions.Contains($ext))
                    $cb = New-Object System.Windows.Forms.CheckBox -Property @{
                        Text="$ext ($cnt)"; Checked=$isChk; AutoSize=$true; Tag=$ext; Margin="6,3,10,3"
                        ForeColor=$script:Theme.TextPrimary
                    }
                    $cb.Add_CheckedChanged({
                        $eTag = [string]$this.Tag
                        if ($this.Checked) { [void]$script:UncheckedExtensions.Remove($eTag) }
                        else { [void]$script:UncheckedExtensions.Add($eTag) }
                        Request-DelayedSaveConfig
                    })
                    $flpFileTypes.Controls.Add($cb)
                    $script:TypeCheckBoxes += $cb
                }
                $lblStatus.Text = (Get-LocText "ScanDoneSummary" $total $extCounts.Count)
            } else {
                $lbl = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "ScanEmptyFlp"); AutoSize=$true; ForeColor=$script:Theme.TextSecondary; Margin="6,6,6,6" }
                $flpFileTypes.Controls.Add($lbl)
                $lblStatus.Text = (Get-LocText "ScanEmptyStatus")
            }
            if (-not $script:IsRunning) { $btnAction.Enabled = $true }
        }
    }
})

function Invoke-ScanFolderTypes {
    if ($null -ne $script:ScanPowerShell) {
        try { $script:ScanPowerShell.Stop() } catch {}
        try { $script:ScanPowerShell.Dispose() } catch {}
        $script:ScanPowerShell = $null
        $script:ScanAsyncResult = $null
    }

    $src = Get-CurrentSourcePath
    $isRenOnly = $rdoRenameOnly.Checked
    $eachSub = ($rdoDestEachSub.Checked -and (-not $isRenOnly))
    $incSub = ($chkSubfolders.Checked -or $eachSub)
    $script:LastScannedKey = "$src|$incSub|$eachSub|$isRenOnly"

    foreach ($oldCb in $script:TypeCheckBoxes) {
        $oldExt = [string]$oldCb.Tag
        if ($oldCb.Checked) { [void]$script:UncheckedExtensions.Remove($oldExt) }
        else { [void]$script:UncheckedExtensions.Add($oldExt) }
    }
    $flpFileTypes.Controls.Clear()
    $script:TypeCheckBoxes = @()

    if ([string]::IsNullOrWhiteSpace($src) -or (-not (Test-Path -LiteralPath $src -PathType Container))) {
        $lbl = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "ScanInvalidPathFlp"); AutoSize=$true; ForeColor=$script:Theme.TextSecondary; Margin="6,6,6,6" }
        $flpFileTypes.Controls.Add($lbl)
        $lblStatus.Text = (Get-LocText "StatusReady")
        return
    }

    $lblSpin = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "ScanStartFlp"); AutoSize=$true; ForeColor=$script:Theme.TextSecondary; Margin="6,6,6,6" }
    $flpFileTypes.Controls.Add($lblSpin)

    $progressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Marquee
    $progressBar.MarqueeAnimationSpeed = 30
    $btnAction.Enabled = $false

    $targetRoot = Get-CurrentTargetPath
    $skipPaths = Get-SkipTargetPaths $targetRoot
    $supportedExts = $SupportedExtensions

    $script:ScanPowerShell = [powershell]::Create()
    $null = $script:ScanPowerShell.AddScript({
        param($sDir, $searchSub, $skips, $validExts, $eachSubMode)
        $counts = @{}
        try {
            $opt = if ($searchSub) { [System.IO.SearchOption]::AllDirectories } else { [System.IO.SearchOption]::TopDirectoryOnly }
            $files = [System.IO.Directory]::EnumerateFiles($sDir, "*.*", $opt)
            foreach ($filePath in $files) {
                $ext = [System.IO.Path]::GetExtension($filePath).ToLowerInvariant()
                if ($validExts -contains $ext) {
                    if ($searchSub -and $skips.Count -gt 0) {
                        $pDir = [System.IO.Path]::GetDirectoryName($filePath)
                        if ($eachSubMode) {
                            $parentLeaf = [System.IO.Path]::GetFileName($pDir).ToLowerInvariant()
                            if ($skips -contains $parentLeaf) { continue }
                        } else {
                            $dirNorm = ($pDir.TrimEnd('\') + '\').ToLowerInvariant()
                            $skipIt = $false
                            foreach ($sp in $skips) { if ($dirNorm.StartsWith($sp)) { $skipIt = $true; break } }
                            if ($skipIt) { continue }
                        }
                    }
                    if (-not $counts.ContainsKey($ext)) { $counts[$ext] = 0 }
                    $counts[$ext]++
                }
            }
        } catch {}
        return $counts
    }).AddArgument($src).AddArgument($incSub).AddArgument($skipPaths).AddArgument($supportedExts).AddArgument($eachSub)

    $script:ScanAsyncResult = $script:ScanPowerShell.BeginInvoke()
    $scanAnimTimer.Start()
}

function Update-AnomalyBanner {
    $limTxt = if ($script:MaxCheckedRatio -ge 999.0) { "∞" } else { Format-Num $script:MaxCheckedRatio }
    $allRule = $script:Rules | Where-Object { $_.Active -and (Test-IsAllRatiosRule $_) } | Select-Object -First 1

    $activeFilterText = ""
    if ($null -ne $allRule) {
        $activeFilterText = (Get-LocText "FilterAllActive")
    } else {
        $activeRatioRules = @($script:Rules | Where-Object { $_.Active -and (-not (Test-IsAllRatiosRule $_)) })
        if ($activeRatioRules.Count -eq 0) {
            $activeFilterText = (Get-LocText "FilterNoneActive")
        } else {
            $rawPts = New-Object System.Collections.Generic.List[double]
            [void]$rawPts.Add(1.0); [void]$rawPts.Add(999.0)
            foreach ($r in $activeRatioRules) {
                if ($r.Op1 -ne "none" -and $r.Val1 -ge 1.0) { [void]$rawPts.Add($r.Val1) }
                if ($r.Op2 -ne "none" -and $r.Val2 -lt 999.0) { [void]$rawPts.Add($r.Val2) }
            }
            $pts = New-Object System.Collections.Generic.List[double]
            foreach ($p in ($rawPts | Sort-Object)) {
                if ($pts.Count -eq 0 -or ([Math]::Abs($p - $pts[$pts.Count - 1]) -gt 1e-7)) { [void]$pts.Add($p) }
            }
            $spans = New-Object System.Collections.Generic.List[string]
            $spanStart = $null
            $wFrom = Get-LocText "FilterFrom"
            $wTo   = Get-LocText "FilterTo"
            for ($i = 0; $i -lt ($pts.Count - 1); $i++) {
                $pA = $pts[$i]; $pB = $pts[$i + 1]
                $mid = if ($pB -ge 999.0) { $pA + 1.0 } else { ($pA + $pB) / 2.0 }
                $covered = @($activeRatioRules | Where-Object { Test-RuleMatch $_ $mid -IgnoreActive }).Count -gt 0
                if ($covered) {
                    if ($null -eq $spanStart) { $spanStart = $pA }
                    if ($i -eq ($pts.Count - 2)) {
                        $sTxt = if ($spanStart -le 1.0) { "$wFrom 1.00" } else { "$wFrom $(Format-Num $spanStart)" }
                        $spans.Add("$sTxt $wTo ∞")
                    }
                } else {
                    if ($null -ne $spanStart) {
                        $sTxt = if ($spanStart -le 1.0) { "$wFrom 1.00" } else { "$wFrom $(Format-Num $spanStart)" }
                        $spans.Add("$sTxt $wTo $(Format-Num $pA)")
                        $spanStart = $null
                    }
                }
            }

            $topDisplay = if ($script:MaxCheckedRatio -ge 999.0) { "∞" } else { Format-Num $script:MaxCheckedRatio }
            $formattedSpans = @($spans | ForEach-Object { $_ -replace ([regex]::Escape("$wTo ∞")), "$wTo $topDisplay" })

            if ($formattedSpans.Count -eq 1 -and $formattedSpans[0] -eq "$wFrom 1.00 $wTo $topDisplay") {
                $activeFilterText = (Get-LocText "FilterFullCoverage" $topDisplay)
            } elseif ($formattedSpans.Count -gt 0) {
                $activeFilterText = (Get-LocText "FilterSpansPrefix") + ($formattedSpans -join "  $(Get-LocText 'CondAnd')  ")
            } else {
                $activeFilterText = (Get-LocText "FilterExactOnly")
            }
        }
    }
    $toolTip.SetToolTip($lblFilterStatusBanner, $activeFilterText)
    if ($activeFilterText.Length -gt 135) { $activeFilterText = $activeFilterText.Substring(0, 132) + "..." }
    $lblFilterStatusBanner.Text = $activeFilterText

    $anom = Get-RangeAnomalies $script:Rules
    if ($anom.HasAnomalies) {
        $parts = @(); $detail = New-Object System.Text.StringBuilder
        [void]$detail.AppendLine((Get-LocText "AnomalyDetailHdr" $limTxt))
        if ($anom.Gaps.Count -gt 0) {
            $gTxt = ($anom.Gaps | ForEach-Object { $_.Text }) -join "; "
            $parts += (Get-LocText "AnomalyGapTag" $gTxt)
            foreach ($g in $anom.Gaps) { [void]$detail.AppendLine("  • " + (Get-LocText "AnomalyGapTag" $g.Text)) }
        }
        if ($anom.Overlaps.Count -gt 0) {
            $oTxt = ($anom.Overlaps | ForEach-Object { $_.Text }) -join "; "
            $parts += (Get-LocText "AnomalyOverlapTag" $oTxt)
            foreach ($o in $anom.Overlaps) { [void]$detail.AppendLine("  • " + (Get-LocText "AnomalyOverlapTag" $o.Text)) }
        }
        $script:LastAnomaliesText = $detail.ToString()
        $bannerText = (Get-LocText "AnomalyBannerPrefix") + ($parts -join "   |   ")
        if ($bannerText.Length -gt 132) { $bannerText = $bannerText.Substring(0, 129) + (Get-LocText "AnomalyBannerMore") }
        $lblAnomalyBanner.Text = $bannerText
        $toolTip.SetToolTip($lblAnomalyBanner, $script:LastAnomaliesText)

        $lblAnomalyBanner.Visible = $true
        $lblAnomalyBanner.Location = New-Object System.Drawing.Point(10, 288)
        $lblAnomalyBanner.Size = New-Object System.Drawing.Size(933, 20)
        $lblFilterStatusBanner.Location = New-Object System.Drawing.Point(10, 310)
        $lblFilterStatusBanner.Size = New-Object System.Drawing.Size(933, 20)
    } else {
        $script:LastAnomaliesText = ""
        $lblAnomalyBanner.Visible = $false
        $lblFilterStatusBanner.Location = New-Object System.Drawing.Point(10, 290)
        $lblFilterStatusBanner.Size = New-Object System.Drawing.Size(933, 32)
    }
}

function Test-ContextMenuInstalled { return ((Test-Path $RegDirKey) -or (Test-Path $RegBgKey)) }

function Update-ContextMenuButton {
    if (Test-ContextMenuInstalled) { $btnContext.Text = (Get-LocText "BtnRemoveContext") }
    else { $btnContext.Text = (Get-LocText "BtnAddContext") }
}

function Update-TargetPathUI {
    $isRen = $rdoRenameOnly.Checked
    if ($isRen) {
        $script:IsFormattingPath = $true
        try {
            $txtTarget.Text = (Get-LocText "TargetRenameOnlyDisplay")
            $toolTip.SetToolTip($txtTarget, (Get-LocText "TargetRenameOnlyTip"))
        } finally { $script:IsFormattingPath = $false }

        $pnlTargetModeGroup.Enabled = $false
        $lblTargetMode.ForeColor = $script:Theme.TextSecondary
        $txtTarget.Enabled = $false
        $btnBrowseTarget.Enabled = $false
        $chkNoSubfolders.Enabled = $false
        $chkSubfolders.Enabled = (-not $script:IsRunning)
        $lblTarget.ForeColor = $script:Theme.TextSecondary
        $pnlCard2.Enabled = $false

        $script:IsUpdatingUI = $true
        try {
            $chkPrefixRatio.Checked = $true
            $chkPrefixRatio.Enabled = $false
        } finally { $script:IsUpdatingUI = $false }
    } else {
        $pnlTargetModeGroup.Enabled = (-not $script:IsRunning)
        $lblTargetMode.ForeColor = $script:Theme.TextPrimary
        $pnlCard2.Enabled = (-not $script:IsRunning)

        $script:IsUpdatingUI = $true
        try {
            $chkPrefixRatio.Checked = $script:UserPrefixRatioChecked
            $chkPrefixRatio.Enabled = (-not $script:IsRunning)
        } finally { $script:IsUpdatingUI = $false }

        if ($rdoDestWork.Checked) {
            Set-PathBoxDisplay (Get-CurrentSourcePath) $false
            $txtTarget.Enabled = $false
            $btnBrowseTarget.Enabled = $false
            $chkNoSubfolders.Checked = $false
            $chkNoSubfolders.Enabled = $false
            $chkSubfolders.Enabled = (-not $script:IsRunning)
            $lblTarget.ForeColor = $script:Theme.TextSecondary
        } elseif ($rdoDestEachSub.Checked) {
            Set-PathBoxDisplay (Get-LocText "TargetEachSubDisplay") $false
            $txtTarget.Enabled = $false
            $btnBrowseTarget.Enabled = $false
            $chkNoSubfolders.Checked = $false
            $chkNoSubfolders.Enabled = $false
            $chkSubfolders.Checked = $true
            $chkSubfolders.Enabled = $false
            $lblTarget.ForeColor = $script:Theme.TextSecondary
        } else {
            Set-PathBoxDisplay $script:TargetPathFull $false
            $txtTarget.Enabled = (-not $script:IsRunning)
            $btnBrowseTarget.Enabled = (-not $script:IsRunning)
            $chkNoSubfolders.Enabled = (-not $script:IsRunning)
            $chkSubfolders.Enabled = (-not $script:IsRunning)
            $lblTarget.ForeColor = $script:Theme.TextPrimary
        }
    }

    if (-not $script:IsRunning) {
        $btnAction.Text = if ($isRen) { Get-LocText "BtnStartRename" } else { Get-LocText "BtnStartSort" }
    }
}

function Refresh-FolderUI {
    if ($script:IsUpdatingUI) { return }
    $script:IsUpdatingUI = $true
    try {
        $activeAllRule = $script:Rules | Where-Object { $_.Active -and (Test-IsAllRatiosRule $_) } | Select-Object -First 1

        foreach ($dr in (Get-DefaultRules)) {
            if (-not ($script:FolderPool | Where-Object { $_.Equals($dr.TargetFolder, [System.StringComparison]::OrdinalIgnoreCase) })) {
                [void]$script:FolderPool.Add($dr.TargetFolder)
            }
        }

        $noSubMode = ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked)
        $usage = @{}
        if (-not $noSubMode) {
            foreach ($r in $script:Rules) { if ($r.Active -and (-not [string]::IsNullOrWhiteSpace($r.TargetFolder))) { if (-not $usage.ContainsKey($r.TargetFolder)) { $usage[$r.TargetFolder]=0 }; $usage[$r.TargetFolder]++ } }
        }

        $prevSel = if ($null -ne $lstFolders.SelectedItem) { $lstFolders.SelectedItem.Name } else { $null }
        $lstFolders.Items.Clear(); $newIdx = -1; $visIdx = 0

        if ($noSubMode) {
            $tShow = Get-CurrentTargetPath
            if (-not [string]::IsNullOrWhiteSpace($tShow)) {
                $actCount = @($script:Rules | Where-Object { $_.Active }).Count
                [void]$lstFolders.Items.Add([PSCustomObject]@{ Name=(Format-ShortPath $tShow 36); Count=$actCount })
                $lstFolders.SelectedIndex = 0
            }
        } else {
            for ($i = 0; $i -lt $script:FolderPool.Count; $i++) {
                $fn = $script:FolderPool[$i]; $cnt = if ($usage.ContainsKey($fn)) { $usage[$fn] } else { 0 }
                if ($cnt -eq 0) { continue }
                [void]$lstFolders.Items.Add([PSCustomObject]@{ Name=$fn; Count=$cnt })
                if ($fn -eq $prevSel) { $newIdx = $visIdx }
                $visIdx++
            }
            if ($newIdx -ge 0) { $lstFolders.SelectedIndex = $newIdx }
        }

        foreach ($rowUI in $script:RuleRows) {
            $rule = $rowUI.Rule
            if ($null -ne $activeAllRule -and $rule -ne $activeAllRule) {
                $rule.Active = $false; $rowUI.ChkActive.Checked = $false; $rowUI.ChkActive.Enabled = $false
            } else {
                $rowUI.ChkActive.Enabled = $true; $rowUI.ChkActive.Checked = $rule.Active
            }

            $rowUI.CmbFolder.Items.Clear()
            foreach ($fn in $script:FolderPool) { [void]$rowUI.CmbFolder.Items.Add($fn) }
            $idx = $script:FolderPool.IndexOf($rule.TargetFolder)
            if ($idx -lt 0 -and $script:FolderPool.Count -gt 0) { $idx = 0; $rule.TargetFolder = $script:FolderPool[0] }
            if ($idx -ge 0) { $rowUI.CmbFolder.SelectedIndex = $idx }

            $rowUI.LblIndicator.BorderStyle = "None"
            $rowUI.LblIndicator.BackColor = [System.Drawing.Color]::Transparent
            if (-not $rule.Active) {
                $rowUI.CmbFolder.Enabled=$false
                $rowUI.LblIndicator.Text=$(if($null -ne $activeAllRule){ Get-LocText "RuleStatusBlocked" }else{ Get-LocText "RuleStatusDisabled" })
                $rowUI.LblIndicator.ForeColor=$script:Theme.TextSecondary
            } elseif ($noSubMode) {
                $rowUI.CmbFolder.Enabled=$false; $rowUI.LblIndicator.Text=(Get-LocText "RuleStatusDirect")
                $rowUI.LblIndicator.ForeColor=$script:Theme.Accent
            } else {
                $rowUI.CmbFolder.Enabled=$true; $cnt = if ($usage.ContainsKey($rule.TargetFolder)) { $usage[$rule.TargetFolder] } else { 1 }
                if (Test-IsAllRatiosRule $rule) {
                    $rowUI.LblIndicator.Text=(Get-LocText "RuleStatusAll"); $rowUI.LblIndicator.ForeColor=$script:Theme.Accent
                } elseif ($cnt -gt 1) {
                    $rowUI.LblIndicator.Text=(Get-LocText "RuleStatusMerged" $cnt); $rowUI.LblIndicator.ForeColor=$script:Theme.MergedText
                } else {
                    $rowUI.LblIndicator.Text=(Get-LocText "RuleStatusCustom"); $rowUI.LblIndicator.ForeColor=$script:Theme.FilterBarText
                }
            }
        }
        Update-AnomalyBanner
        Update-RenameButtonState
    } finally { $script:IsUpdatingUI = $false }
}

function Rebuild-RulesPanel {
    Sort-RulesList $script:Rules
    $pnlRules.SuspendLayout()
    try {
        while ($pnlRules.Controls.Count -gt 0) { $c=$pnlRules.Controls[0]; $pnlRules.Controls.RemoveAt(0); $c.Dispose() }
        $script:RuleRows = @()
        $editIcon = [string][char]0x270E

        for ($i = 0; $i -lt $script:Rules.Count; $i++) {
            $rule = $script:Rules[$i]; $y = 6 + ($i * 36)
            $chk = New-Object System.Windows.Forms.CheckBox -Property @{ Location="6,$($y+2)"; Size="20,22"; Checked=$rule.Active; Tag=$rule; ForeColor=$script:Theme.TextPrimary }
            $chk.Add_CheckedChanged({
                if ($script:IsUpdatingUI) { return }
                $rTarget = $this.Tag
                if ($this.Checked -and (Test-IsAllRatiosRule $rTarget)) {
                    $othersAct = @($script:Rules | Where-Object { $_ -ne $rTarget -and $_.Active })
                    if ($othersAct.Count -gt 0) {
                        if ([System.Windows.Forms.MessageBox]::Show((Get-LocText "ConfirmEnableAllMsg"), (Get-LocText "ConfirmEnableAllTitle"), "YesNo", "Question") -ne "Yes") {
                            $script:IsUpdatingUI = $true; $this.Checked = $false; $script:IsUpdatingUI = $false; return
                        }
                    }
                }
                $rTarget.Active = $this.Checked
                Refresh-FolderUI
                Request-DelayedSaveConfig
            })

            $disp = "$(if($rule.IsCustom){'* '}else{''})$($rule.Name) ($(Format-RuleCondition $rule))"
            $lbl = New-Object System.Windows.Forms.Label -Property @{ Text=$disp; Location="28,$($y+4)"; Size="246,22"; ForeColor=$script:Theme.TextPrimary }
            if ($rule.IsCustom) { $lbl.ForeColor=$script:Theme.Accent; $lbl.Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold) }
            $toolTip.SetToolTip($lbl, $disp)

            $cmb = New-Object System.Windows.Forms.ComboBox -Property @{
                Location="278,$($y+1)"; Size="156,24"; DropDownStyle="DropDownList"; Tag=$rule
                BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary
            }
            $cmb.Add_SelectedIndexChanged({ if (-not $script:IsUpdatingUI -and $null -ne $this.SelectedItem) { $this.Tag.TargetFolder=[string]$this.SelectedItem; Refresh-FolderUI; Request-DelayedSaveConfig } })
            
            $ind = New-Object System.Windows.Forms.Label -Property @{
                Location="440,$($y+2)"; Size="88,22"; TextAlign="MiddleCenter"; Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold); BorderStyle="None"
            }

            $bEd = New-Object System.Windows.Forms.Button -Property @{
                Text=$editIcon; Location="536,$($y+1)"; Size="32,24"; Font=New-Object System.Drawing.Font("Segoe UI Symbol",9.5); FlatStyle="Flat"
                BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary; Tag=$rule
            }
            $bEd.FlatAppearance.BorderSize = 0
            $toolTip.SetToolTip($bEd, (Get-LocText "TipEditRule"))
            $bEd.Add_Click({
                $tr = $this.Tag; $out = Show-RuleDialog $form $tr
                if ($null -ne $out) {
                    if ($out.Mode -eq "ReplaceAll") { $script:Rules.Clear(); foreach ($nr in $out.Rules) { [void]$script:Rules.Add($nr) } }
                    else { $ed=$out.Rule; $tr.Name=$ed.Name; $tr.Op1=$ed.Op1; $tr.Val1=$ed.Val1; $tr.Expr1=$ed.Expr1; $tr.Op2=$ed.Op2; $tr.Val2=$ed.Val2; $tr.Expr2=$ed.Expr2; $tr.Active=$ed.Active; $tr.TargetFolder=$ed.TargetFolder }
                    Rebuild-RulesPanel; Request-DelayedSaveConfig
                }
            })

            $bDl = New-Object System.Windows.Forms.Button -Property @{
                Text="X"; Location="573,$($y+1)"; Size="26,24"; ForeColor=[System.Drawing.Color]::FromArgb(239, 68, 68); FlatStyle="Flat"
                BackColor=$script:Theme.ButtonBg; Enabled=($script:Rules.Count -gt 1); Tag=$rule
            }
            $bDl.FlatAppearance.BorderSize = 0
            $toolTip.SetToolTip($bDl, (Get-LocText "TipDeleteRule"))
            $bDl.Add_Click({
                if ($script:Rules.Count -le 1) { return }
                $tr = $this.Tag; $res = Show-DeleteRuleDialog $form $tr
                if ($res.Action -eq "Cancel") { return }
                if ($res.Action -eq "ExtendLeft" -and $null -ne $res.LeftOrig) { $res.LeftOrig.Op2=$res.LeftNew.Op2; $res.LeftOrig.Val2=$res.LeftNew.Val2; $res.LeftOrig.Expr2=$res.LeftNew.Expr2 }
                elseif ($res.Action -eq "ExtendRight" -and $null -ne $res.RightOrig) { $res.RightOrig.Op1=$res.RightNew.Op1; $res.RightOrig.Val1=$res.RightNew.Val1; $res.RightOrig.Expr1=$res.RightNew.Expr1 }
                [void]$script:Rules.Remove($tr); Rebuild-RulesPanel; Request-DelayedSaveConfig
            })

            $pnlRules.Controls.AddRange(@($chk,$lbl,$cmb,$ind,$bEd,$bDl))
            $script:RuleRows += [PSCustomObject]@{ Rule=$rule; ChkActive=$chk; CmbFolder=$cmb; LblIndicator=$ind }
        }
    } finally { $pnlRules.ResumeLayout() }
    Refresh-FolderUI
}

function Set-RunningUI([bool]$Running) {
    $script:IsRunning = $Running
    Save-AppState $Running
    $pnlCard1.Enabled = (-not $Running)
    $pnlCard2.Enabled = (-not $Running -and (-not $rdoRenameOnly.Checked))
    $btnReset.Enabled    = (-not $Running)
    $btnSettings.Enabled = (-not $Running)
    $btnContext.Enabled  = (-not $Running)
    $btnHelp.Enabled     = (-not $Running)

    if ($Running) {
        $btnUndo.Enabled = $false
        $btnAction.Text = (Get-LocText "BtnStop")
        $btnAction.BackColor = $script:Theme.DangerBg
        $btnAction.ForeColor = $script:Theme.DangerText
    } else {
        $btnAction.BackColor = $script:Theme.Accent
        $btnAction.ForeColor = $script:Theme.AccentText
        Update-TargetPathUI
        Refresh-FolderUI
        Update-UndoButton
    }
}

# ==============================================================================
# JSON Configuration
# ==============================================================================
function Save-Config {
    $rulesData = @($script:Rules | ForEach-Object { [ordered]@{ Id=$_.Id; Name=$_.Name; Op1=$_.Op1; Val1=$_.Val1; Expr1=$_.Expr1; Op2=$_.Op2; Val2=$_.Val2; Expr2=$_.Expr2; Active=$_.Active; IsCustom=$_.IsCustom; TargetFolder=$_.TargetFolder } })
    $tMode = if ($rdoDestEachSub.Checked) { "EachSub" } elseif ($rdoDestCustom.Checked) { "Custom" } else { "Work" }
    $opMode = if ($rdoRenameOnly.Checked) { "Rename" } elseif ($rdoMove.Checked) { "Move" } else { "Copy" }
    $savedTarget = if ($rdoDestCustom.Checked) { Get-CurrentTargetPath } else { $script:TargetPathFull }
    $cfg = [ordered]@{
        ConfigVersion=2; Language=$script:LanguageSetting; SourceFolder=(Get-CurrentSourcePath); TargetMode=$tMode; TargetFolder=$savedTarget
        NoSubfolders=$chkNoSubfolders.Checked; IncludeSubfolders=$chkSubfolders.Checked; OperationMode=$opMode
        PrefixRatioInName=[bool]$script:UserPrefixRatioChecked; MaxCheckedRatio=$script:MaxCheckedRatio; RatioTolerance=$script:RatioTolerance
        UncheckedExtensions=@($script:UncheckedExtensions); FolderPool=@($script:FolderPool); Rules=$rulesData
    }
    try { Set-Content -LiteralPath $ConfigPath -Value ($cfg | ConvertTo-Json -Depth 5) -Encoding UTF8 }
    catch { Write-ErrorLog "Failed to save config.json: $($_.Exception.Message)" }
}

function Load-Config {
    if (Test-Path -LiteralPath $ConfigPath) {
        try {
            $cfg = (Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8) | ConvertFrom-Json
            if ($null -ne $cfg.SourceFolder) { Set-PathBoxDisplay ([string]$cfg.SourceFolder) $true }
            if ($null -ne $cfg.TargetMode) {
                if ($cfg.TargetMode -eq "EachSub") { $rdoDestEachSub.Checked = $true }
                elseif ($cfg.TargetMode -eq "Custom") { $rdoDestCustom.Checked = $true }
                else { $rdoDestWork.Checked = $true }
            } elseif ($null -ne $cfg.UseSourceAsTarget) {
                if ($cfg.UseSourceAsTarget) { $rdoDestWork.Checked = $true } else { $rdoDestCustom.Checked = $true }
            }
            if ($null -ne $cfg.TargetFolder) { Set-PathBoxDisplay ([string]$cfg.TargetFolder) $false }
            if ($null -ne $cfg.NoSubfolders) { $chkNoSubfolders.Checked = [bool]$cfg.NoSubfolders }
            if ($null -ne $cfg.IncludeSubfolders) { $chkSubfolders.Checked = [bool]$cfg.IncludeSubfolders }
            if ($null -ne $cfg.MaxCheckedRatio -and ([double]$cfg.MaxCheckedRatio -gt 1.0 -and [double]$cfg.MaxCheckedRatio -le 999.0)) { $script:MaxCheckedRatio = [double]$cfg.MaxCheckedRatio }
            if ($null -ne $cfg.RatioTolerance -and ([double]$cfg.RatioTolerance -ge 0.0 -and [double]$cfg.RatioTolerance -le 0.1)) { $script:RatioTolerance = [double]$cfg.RatioTolerance }
            if ($null -ne $cfg.UncheckedExtensions) {
                $script:UncheckedExtensions.Clear()
                foreach ($ue in $cfg.UncheckedExtensions) { if (-not [string]::IsNullOrWhiteSpace([string]$ue)) { [void]$script:UncheckedExtensions.Add(([string]$ue).ToLowerInvariant()) } }
            }
            if ($null -ne $cfg.PrefixRatioInName) {
                $script:UserPrefixRatioChecked = [bool]$cfg.PrefixRatioInName
                $chkPrefixRatio.Checked = $script:UserPrefixRatioChecked
            }
            if ($cfg.OperationMode -eq "Rename") { $rdoRenameOnly.Checked = $true }
            elseif ($cfg.OperationMode -eq "Move") { $rdoMove.Checked = $true }
            else { $rdoCopy.Checked = $true }

            $isNewVer = ($null -ne $cfg.ConfigVersion -and [int]$cfg.ConfigVersion -ge 2)
            if ($isNewVer -and $null -ne $cfg.FolderPool -and $cfg.FolderPool.Count -gt 0) {
                $script:FolderPool.Clear()
                foreach ($fp in $cfg.FolderPool) { $n=[string]$fp; if ((Test-ValidFolderName $n) -and -not ($script:FolderPool | Where-Object {$_.Equals($n,[System.StringComparison]::OrdinalIgnoreCase)})) { [void]$script:FolderPool.Add($n) } }
            }
            if ($isNewVer -and $null -ne $cfg.Rules -and $cfg.Rules.Count -gt 0) {
                $script:Rules.Clear()
                foreach ($sr in $cfg.Rules) {
                    $tn = ([string]$sr.TargetFolder).Trim(); if (-not (Test-ValidFolderName $tn)) { $tn = $script:FolderPool[0] }
                    if (-not ($script:FolderPool | Where-Object {$_.Equals($tn,[System.StringComparison]::OrdinalIgnoreCase)})) { $script:FolderPool.Insert(0,$tn) }
                    if ($null -ne $sr.Op1) {
                        [void]$script:Rules.Add([PSCustomObject]@{ Id=[string]$sr.Id; Name=[string]$sr.Name; Op1=[string]$sr.Op1; Val1=[double]$sr.Val1; Expr1=[string]$sr.Expr1; Op2=[string]$sr.Op2; Val2=[double]$sr.Val2; Expr2=[string]$sr.Expr2; Active=[bool]$sr.Active; IsCustom=[bool]$sr.IsCustom; TargetFolder=$tn })
                    }
                }
            }
        } catch {
            Write-ErrorLog "Failed to load config.json: $($_.Exception.Message)"
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($InitialFolder)) {
        $init = $InitialFolder.Trim().Trim('"'); if ($init -match '^[A-Za-z]:$') { $init += '\' }
        if (Test-Path -LiteralPath $init -PathType Container) { Set-PathBoxDisplay $init $true }
    }
    Update-TargetPathUI; Rebuild-RulesPanel; Update-ContextMenuButton; Update-UndoButton
    $script:ConfigLoaded = $true
}

# ==============================================================================
# IPC Timer
# ==============================================================================
$ipcTimer = New-Object System.Windows.Forms.Timer -Property @{ Interval = 400 }
$ipcTimer.Add_Tick({
    if ($script:IsRunning) { return }
    if (Test-Path -LiteralPath $IpcReqPath) {
        $reqFolder = ""
        try { $reqFolder = (Get-Content -LiteralPath $IpcReqPath -Raw -Encoding UTF8).Trim() } catch {}
        try { Remove-Item -LiteralPath $IpcReqPath -Force } catch {}

        try {
            if ($form.WindowState -eq [System.Windows.Forms.FormWindowState]::Minimized) { [void][Win32Dwm]::ShowWindow($form.Handle, 9) }
            [void][Win32Dwm]::SetForegroundWindow($form.Handle)
            $form.Activate()
        } catch {}

        if (-not [string]::IsNullOrWhiteSpace($reqFolder) -and (Test-Path -LiteralPath $reqFolder -PathType Container)) {
            if (-not $reqFolder.Equals((Get-CurrentSourcePath), [System.StringComparison]::OrdinalIgnoreCase)) {
                $ans = [System.Windows.Forms.MessageBox]::Show((Get-LocText "IpcLoadNewPrompt" (Format-ShortPath $reqFolder 70)), (Get-LocText "AlreadyRunningTitle"), "YesNo", "Question")
                if ($ans -eq [System.Windows.Forms.DialogResult]::Yes) {
                    Set-PathBoxDisplay $reqFolder $true
                    Update-TargetPathUI; Invoke-ScanFolderTypes; Refresh-FolderUI; Request-DelayedSaveConfig
                }
            } else {
                [System.Windows.Forms.MessageBox]::Show((Get-LocText "IpcAlreadyOpenSame"), (Get-LocText "AlreadyRunningTitle"), "OK", "Information")
            }
        } else {
            [System.Windows.Forms.MessageBox]::Show((Get-LocText "IpcAlreadyOpenNoMulti"), (Get-LocText "AlreadyRunningTitle"), "OK", "Information")
        }
    }
})

# ==============================================================================
# UI Events
# ==============================================================================
$btnBrowseSource.Add_Click({
    $fbd = New-Object System.Windows.Forms.FolderBrowserDialog -Property @{ Description=(Get-LocText "BrowseSourceDesc") }
    $curSrc = Get-CurrentSourcePath
    if (-not [string]::IsNullOrWhiteSpace($curSrc) -and (Test-Path -LiteralPath $curSrc)) { $fbd.SelectedPath = $curSrc }
    if ($fbd.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK) {
        Set-PathBoxDisplay $fbd.SelectedPath $true
        Update-TargetPathUI; Invoke-ScanFolderTypes; Refresh-FolderUI; Request-DelayedSaveConfig
    }
    $fbd.Dispose()
})
$btnScanContent.Add_Click({ Invoke-ScanFolderTypes })
$chkSubfolders.Add_CheckedChanged({ if (-not $script:IsUpdatingUI) { Invoke-ScanFolderTypes; Request-DelayedSaveConfig } })

$txtSource.Add_Enter({
    $script:IsFormattingPath = $true
    $txtSource.Text = $script:SourcePathFull
    $script:IsFormattingPath = $false
})
$txtSource.Add_Leave({
    $script:SourcePathFull = $txtSource.Text.Trim()
    Set-PathBoxDisplay $script:SourcePathFull $true
    Update-TargetPathUI; Refresh-FolderUI
    $isRenOnly = $rdoRenameOnly.Checked
    $eachSub = ($rdoDestEachSub.Checked -and (-not $isRenOnly))
    $incSub = ($chkSubfolders.Checked -or $eachSub)
    $k = "$($script:SourcePathFull)|$incSub|$eachSub|$isRenOnly"
    if ($k -ne $script:LastScannedKey) { Invoke-ScanFolderTypes }
})
$txtSource.Add_TextChanged({
    if ($script:IsFormattingPath) { return }
    $script:SourcePathFull = $txtSource.Text.Trim()
    if ($rdoDestWork.Checked -and (-not $rdoRenameOnly.Checked)) { Set-PathBoxDisplay $script:SourcePathFull $false }
    Request-DelayedSaveConfig
})

$btnBrowseTarget.Add_Click({
    $fbd = New-Object System.Windows.Forms.FolderBrowserDialog -Property @{ Description=(Get-LocText "BrowseTargetDesc") }
    $curTgt = Get-CurrentTargetPath
    if (-not [string]::IsNullOrWhiteSpace($curTgt) -and (Test-Path -LiteralPath $curTgt)) { $fbd.SelectedPath = $curTgt }
    if ($fbd.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK) {
        Set-PathBoxDisplay $fbd.SelectedPath $false
        Refresh-FolderUI; Request-DelayedSaveConfig
    }
    $fbd.Dispose()
})
$txtTarget.Add_Enter({
    if ($rdoDestCustom.Checked -and (-not $rdoRenameOnly.Checked)) {
        $script:IsFormattingPath = $true
        $txtTarget.Text = $script:TargetPathFull
        $script:IsFormattingPath = $false
    }
})
$txtTarget.Add_Leave({
    if ($rdoDestCustom.Checked -and (-not $rdoRenameOnly.Checked)) {
        $script:TargetPathFull = $txtTarget.Text.Trim()
        Set-PathBoxDisplay $script:TargetPathFull $false
        Refresh-FolderUI
    }
})
$txtTarget.Add_TextChanged({
    if ($script:IsFormattingPath -or (-not $rdoDestCustom.Checked) -or $rdoRenameOnly.Checked) { return }
    $script:TargetPathFull = $txtTarget.Text.Trim()
    Request-DelayedSaveConfig
})

$rdoDestWork.Add_CheckedChanged({
    if ($rdoDestWork.Checked) { Update-TargetPathUI; Refresh-FolderUI; if ($script:ConfigLoaded) { Invoke-ScanFolderTypes }; Request-DelayedSaveConfig }
})
$rdoDestEachSub.Add_CheckedChanged({
    if ($rdoDestEachSub.Checked) { Update-TargetPathUI; Refresh-FolderUI; if ($script:ConfigLoaded) { Invoke-ScanFolderTypes }; Request-DelayedSaveConfig }
})
$rdoDestCustom.Add_CheckedChanged({
    if ($rdoDestCustom.Checked) { Update-TargetPathUI; Refresh-FolderUI; if ($script:ConfigLoaded) { Invoke-ScanFolderTypes }; Request-DelayedSaveConfig }
})

$chkNoSubfolders.Add_CheckedChanged({ Refresh-FolderUI; Request-DelayedSaveConfig })
$rdoCopy.Add_CheckedChanged({
    if ($rdoCopy.Checked) { Update-TargetPathUI; Refresh-FolderUI; if ($script:ConfigLoaded) { Invoke-ScanFolderTypes }; Request-DelayedSaveConfig }
})
$rdoMove.Add_CheckedChanged({
    if ($rdoMove.Checked) { Update-TargetPathUI; Refresh-FolderUI; if ($script:ConfigLoaded) { Invoke-ScanFolderTypes }; Request-DelayedSaveConfig }
})
$rdoRenameOnly.Add_CheckedChanged({
    if ($rdoRenameOnly.Checked) { Update-TargetPathUI; Refresh-FolderUI; if ($script:ConfigLoaded) { Invoke-ScanFolderTypes }; Request-DelayedSaveConfig }
})
$chkPrefixRatio.Add_CheckedChanged({
    if (-not $script:IsUpdatingUI -and $chkPrefixRatio.Enabled) {
        $script:UserPrefixRatioChecked = $chkPrefixRatio.Checked
        Request-DelayedSaveConfig
    }
})
$lstFolders.Add_SelectedIndexChanged({ Update-RenameButtonState })

$btnAddRule.Add_Click({
    $out = Show-RuleDialog $form
    if ($null -ne $out) {
        if ($out.Mode -eq "ReplaceAll") { $script:Rules.Clear(); foreach ($nr in $out.Rules) { [void]$script:Rules.Add($nr) } }
        else { [void]$script:Rules.Add($out.Rule) }
        Rebuild-RulesPanel; Request-DelayedSaveConfig
    }
})

$btnAddFolder.Add_Click({
    $nn = $txtNewFolder.Text.Trim()
    if (-not (Test-ValidFolderName $nn)) { [System.Windows.Forms.MessageBox]::Show((Get-LocText "InvalidFolderMsg"), (Get-LocText "InvalidFolderTitle"), "OK", "Warning"); return }
    if ($script:FolderPool | Where-Object { $_.Equals($nn,[System.StringComparison]::OrdinalIgnoreCase) }) { [System.Windows.Forms.MessageBox]::Show((Get-LocText "FolderAlreadyExists" $nn), (Get-LocText "InfoTitle"), "OK", "Information"); return }
    $script:FolderPool.Insert(0,$nn); $txtNewFolder.Clear(); Refresh-FolderUI; $lstFolders.SelectedIndex=0; Request-DelayedSaveConfig
})
$txtNewFolder.Add_KeyDown({ param($s,$e); if ($e.KeyCode -eq "Enter") { $e.SuppressKeyPress=$true; $btnAddFolder.PerformClick() } })

$btnRenameFolder.Add_Click({
    if ($rdoRenameOnly.Checked -or ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked) -or $rdoDestEachSub.Checked) { return }
    if ($null -eq $lstFolders.SelectedItem) { [System.Windows.Forms.MessageBox]::Show((Get-LocText "SelectFolderInList"), (Get-LocText "InfoTitle"), "OK", "Information"); return }
    $old = $lstFolders.SelectedItem.Name
    $tRoot = Get-CurrentTargetPath
    if (-not [string]::IsNullOrWhiteSpace($tRoot) -and [System.IO.Directory]::Exists((Join-Path $tRoot $old))) {
        [System.Windows.Forms.MessageBox]::Show((Get-LocText "CannotRenameExistingFolder" $old), (Get-LocText "ForbiddenTitle"), "OK", "Warning"); return
    }
    $new = Show-RenameDialog $form $old
    if ($null -eq $new -or $new -eq $old) { return }
    if (-not (Test-ValidFolderName $new)) { [System.Windows.Forms.MessageBox]::Show((Get-LocText "InvalidFolderMsg"), (Get-LocText "ErrorTitle"), "OK", "Error"); return }
    $poolIdx = $script:FolderPool.IndexOf($old)
    for ($i=0;$i -lt $script:FolderPool.Count;$i++) { if ($i -ne $poolIdx -and $script:FolderPool[$i].Equals($new,[System.StringComparison]::OrdinalIgnoreCase)) { [System.Windows.Forms.MessageBox]::Show((Get-LocText "FolderAlreadyExists" $new), (Get-LocText "WarningTitle"), "OK", "Warning"); return } }
    if ($poolIdx -ge 0) { $script:FolderPool[$poolIdx] = $new }
    foreach ($r in $script:Rules) { if ($r.TargetFolder -eq $old) { $r.TargetFolder=$new } }
    Refresh-FolderUI
    for ($v=0;$v -lt $lstFolders.Items.Count;$v++) { if ($lstFolders.Items[$v].Name -eq $new) { $lstFolders.SelectedIndex=$v; break } }
    Request-DelayedSaveConfig
})

$btnDeleteFolder.Add_Click({
    if ($null -eq $lstFolders.SelectedItem) { [System.Windows.Forms.MessageBox]::Show((Get-LocText "SelectFolderInList"), (Get-LocText "InfoTitle"), "OK", "Information"); return }
    if ($script:FolderPool.Count -le 1) { return }
    $sel = $lstFolders.SelectedItem.Name
    if (@($script:Rules | Where-Object { $_.Active -and $_.TargetFolder -eq $sel }).Count -gt 0) { return }
    [void]$script:FolderPool.Remove($sel); Refresh-FolderUI; Request-DelayedSaveConfig
})

$btnSettings.Add_Click({ Show-SettingsDialog $form })
$btnHelp.Add_Click({ Show-HelpDialog $form })

$btnContext.Add_Click({
    try {
        if (Test-ContextMenuInstalled) {
            Remove-Item -Path $RegDirKey -Recurse -Force -ErrorAction SilentlyContinue; Remove-Item -Path $RegBgKey -Recurse -Force -ErrorAction SilentlyContinue
            Update-ContextMenuButton; [System.Windows.Forms.MessageBox]::Show((Get-LocText "ContextRemovedMsg"), (Get-LocText "DoneTitle"), "OK", "Information")
        } else {
            $cmdDir = "powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$ScriptPath`" -InitialFolder `"%1`""
            $cmdBg  = "powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$ScriptPath`" -InitialFolder `"%V`""
            $ctxLbl = Get-LocText "ContextMenuLabel"
            New-Item -Path $RegDirKey -Value $ctxLbl -Force | Out-Null; New-Item -Path "$RegDirKey\command" -Value $cmdDir -Force | Out-Null
            New-Item -Path $RegBgKey  -Value $ctxLbl -Force | Out-Null; New-Item -Path "$RegBgKey\command" -Value $cmdBg -Force | Out-Null
            if (Test-Path -LiteralPath $IconPath) { Set-ItemProperty -Path $RegDirKey -Name "Icon" -Value $IconPath; Set-ItemProperty -Path $RegBgKey -Name "Icon" -Value $IconPath }
            Update-ContextMenuButton; [System.Windows.Forms.MessageBox]::Show((Get-LocText "ContextAddedMsg"), (Get-LocText "DoneTitle"), "OK", "Information")
        }
    } catch { [System.Windows.Forms.MessageBox]::Show((Get-LocText "ContextErrorMsg" $_.Exception.Message), (Get-LocText "ErrorTitle"), "OK", "Error") }
})

$btnReset.Add_Click({
    if ([System.Windows.Forms.MessageBox]::Show((Get-LocText "ResetConfirmMsg"), (Get-LocText "ResetConfirmTitle"), "YesNo", "Question") -eq [System.Windows.Forms.DialogResult]::Yes) {
        $script:Rules.Clear(); $script:FolderPool.Clear(); $script:UncheckedExtensions.Clear()
        foreach ($dr in (Get-DefaultRules)) { [void]$script:Rules.Add($dr); [void]$script:FolderPool.Add($dr.TargetFolder) }
        $script:MaxCheckedRatio = 3.0; $script:RatioTolerance = 0.005; $script:UserPrefixRatioChecked = $true; $chkPrefixRatio.Checked = $true
        $rdoCopy.Checked=$true; $rdoDestWork.Checked=$true; $chkNoSubfolders.Checked=$false; $chkSubfolders.Checked=$false
        Update-TargetPathUI; Rebuild-RulesPanel; Invoke-ScanFolderTypes; Request-DelayedSaveConfig
    }
})

# ==============================================================================
# UNDO Button (Safe Undo with file size & timestamp verification)
# ==============================================================================
$btnUndo.Add_Click({
    if ([string]::IsNullOrWhiteSpace($script:UndoPath)) { $script:UndoPath = Join-Path $ScriptDir "last_action.json" }
    if (-not (Test-Path -LiteralPath $script:UndoPath)) { Update-UndoButton; return }
    try {
        $undo = (Get-Content -LiteralPath $script:UndoPath -Raw -Encoding UTF8) | ConvertFrom-Json
    } catch {
        Write-ErrorLog "Failed to load Undo history ('$($script:UndoPath)'): $($_.Exception.Message)"
        [System.Windows.Forms.MessageBox]::Show((Get-LocText "UndoCorruptMsg"), (Get-LocText "ErrorTitle"), "OK", "Error"); return
    }

    $ops = @($undo.Operations)
    $dirs = @($undo.CreatedFolders)
    $isUndoRename = ($undo.Mode -eq "Rename")
    $isUndoMove = ($undo.Mode -eq "Move" -or $isUndoRename)
    $overwrittenCnt = @($ops | Where-Object { $_.Overwritten }).Count

    $modeTitle = if ($isUndoRename) { Get-LocText "ModeRenameLabel" } elseif ($isUndoMove) { Get-LocText "ModeMoveLabel" } else { Get-LocText "ModeCopyLabel" }
    $sbUndo = New-Object System.Text.StringBuilder
    [void]$sbUndo.AppendLine((Get-LocText "UndoConfirmHdr"))
    [void]$sbUndo.AppendLine((Get-LocText "UndoTimestamp" $undo.Timestamp))
    [void]$sbUndo.AppendLine((Get-LocText "UndoOrigMode" $modeTitle))
    [void]$sbUndo.AppendLine((Get-LocText "UndoSourceDir" (Format-ShortPath ([string]$undo.SourceDir) 72)))
    if (-not $isUndoRename) {
        [void]$sbUndo.AppendLine((Get-LocText "UndoTargetRoot" (Format-ShortPath ([string]$undo.TargetRoot) 72)))
    }
    [void]$sbUndo.AppendLine("")

    $actCount = $ops.Count - $overwrittenCnt
    if ($isUndoRename) {
        [void]$sbUndo.AppendLine((Get-LocText "UndoActRename" $actCount))
    } elseif ($isUndoMove) {
        [void]$sbUndo.AppendLine((Get-LocText "UndoActMove" $actCount))
    } else {
        [void]$sbUndo.AppendLine((Get-LocText "UndoActCopy" $actCount))
    }
    foreach ($op in $ops) {
        if ($op.Overwritten) {
            [void]$sbUndo.AppendLine((Get-LocText "UndoSkippedOverwritten" (Format-ShortPath ([string]$op.Destination) 65)))
        } elseif ($isUndoMove) {
            [void]$sbUndo.AppendLine("  • $(Format-ShortPath ([string]$op.Destination) 40)  --->  $(Format-ShortPath ([string]$op.Source) 40)")
        } else {
            [void]$sbUndo.AppendLine((Get-LocText "UndoDeleteCopyLine" (Format-ShortPath ([string]$op.Destination) 70)))
        }
    }

    if ($dirs.Count -gt 0) {
        [void]$sbUndo.AppendLine((Get-LocText "UndoDirsHeader"))
        foreach ($d in $dirs) { [void]$sbUndo.AppendLine("  • $(Format-ShortPath ([string]$d) 72)") }
    }
    if ($overwrittenCnt -gt 0) {
        [void]$sbUndo.AppendLine((Get-LocText "UndoOverwrittenWarn" $overwrittenCnt))
    }
    [void]$sbUndo.AppendLine((Get-LocText "UndoFinalQuestion"))

    $dlgUndo = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "UndoDlgTitle"); Size="700,480"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($dlgUndo.Handle, 20, [ref]$useDark, 4) } catch {}

    $txtU = New-Object System.Windows.Forms.TextBox -Property @{
        Location="15,15"; Size="655,365"; Multiline=$true; ReadOnly=$true; ScrollBars="Both"; WordWrap=$false; TabStop=$false
        BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary; Text=$sbUndo.ToString()
    }
    $bUndoGo = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnUndoExecute"); Location="400,394"; Size="140,34"; FlatStyle="Flat"; DialogResult="OK"; BackColor=$script:Theme.DangerBg; ForeColor=$script:Theme.DangerText }
    $bUndoGo.FlatAppearance.BorderSize = 0
    $bUndoCan = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnCancel"); Location="550,394"; Size="120,34"; FlatStyle="Flat"; DialogResult="Cancel"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bUndoCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $dlgUndo.Controls.AddRange(@($txtU,$bUndoGo,$bUndoCan)); $dlgUndo.AcceptButton=$bUndoGo; $dlgUndo.CancelButton=$bUndoCan
    $dlgUndo.Add_Shown({ Clear-DialogTextSelection $dlgUndo $bUndoGo })
    $uRes = $dlgUndo.ShowDialog($form); $dlgUndo.Dispose()
    if ($uRes -ne [System.Windows.Forms.DialogResult]::OK) { return }

    if (Test-Path -LiteralPath $LogPath) { try { Remove-Item -LiteralPath $LogPath -Force } catch {} }
    $restored = 0; $removedDirs = 0; $undoErrs = 0; $skippedModified = 0

    for ($i = $ops.Count - 1; $i -ge 0; $i--) {
        $op = $ops[$i]
        if ($op.Overwritten) { continue }
        try {
            if (Test-Path -LiteralPath $op.Destination) {
                if ($null -ne $op.DestSize -and $null -ne $op.DestTicks) {
                    $curInfo = [System.IO.FileInfo]::new($op.Destination)
                    if ($curInfo.Length -ne [long]$op.DestSize -or $curInfo.LastWriteTimeUtc.Ticks -ne [long]$op.DestTicks) {
                        $skippedModified++; $undoErrs++
                        Write-ErrorLog "Undo skipped (file modified externally): '$($op.Destination)' was edited or replaced after sorting."
                        continue
                    }
                }
                if ($isUndoMove) {
                    $srcParent = [System.IO.Path]::GetDirectoryName($op.Source)
                    if (-not [System.IO.Directory]::Exists($srcParent)) { [void][System.IO.Directory]::CreateDirectory($srcParent) }
                    if (-not (Test-Path -LiteralPath $op.Source)) {
                        Move-Item -LiteralPath $op.Destination -Destination $op.Source
                        $restored++
                    } else {
                        $undoErrs++; Write-ErrorLog "Undo (Move/Rename): Another file already exists at original path '$($op.Source)'."
                    }
                } else {
                    Remove-Item -LiteralPath $op.Destination -Force
                    $restored++
                }
            }
        } catch {
            $undoErrs++; Write-ErrorLog "Undo error for '$($op.Destination)': $($_.Exception.Message)"
        }
    }

    for ($i = $dirs.Count - 1; $i -ge 0; $i--) {
        $d = [string]$dirs[$i]
        try {
            if ([System.IO.Directory]::Exists($d)) {
                $entries = [System.IO.Directory]::GetFileSystemEntries($d)
                if ($entries.Count -eq 0) {
                    [System.IO.Directory]::Delete($d)
                    $removedDirs++
                }
            }
        } catch {
            $undoErrs++; Write-ErrorLog "Failed to remove empty folder '$d': $($_.Exception.Message)"
        }
    }

    try { Remove-Item -LiteralPath $script:UndoPath -Force }
    catch { $undoErrs++; Write-ErrorLog "Failed to remove '$($script:UndoPath)': $($_.Exception.Message)" }

    Update-UndoButton; Refresh-FolderUI; Invoke-ScanFolderTypes

    $uMsg = (Get-LocText "UndoDoneHeader")
    $uMsg += if ($isUndoRename) { Get-LocText "UndoDoneRenamed" $restored }
             elseif ($isUndoMove) { Get-LocText "UndoDoneMoved" $restored }
             else { Get-LocText "UndoDoneCopied" $restored }
    $uMsg += (Get-LocText "UndoDoneDirs" $removedDirs)
    if ($skippedModified -gt 0) { $uMsg += (Get-LocText "UndoDoneSkippedMod" $skippedModified) }
    if ($undoErrs -gt 0) { $uMsg += (Get-LocText "UndoDoneErrs" $undoErrs) }
    $lblStatus.Text = (Get-LocText "UndoDoneStatus" $restored $removedDirs $undoErrs)
    Show-SummaryDialog $form $uMsg $undoErrs $false (Get-LocText "SumTitleUndo")
})

$form.Add_FormClosing({
    param($s,$e)
    if ($script:IsRunning) {
        $ans = [System.Windows.Forms.MessageBox]::Show((Get-LocText "ClosingRunningMsg"), (Get-LocText "ClosingRunningTitle"), "YesNo", "Warning")
        if ($ans -eq [System.Windows.Forms.DialogResult]::Yes) { $script:CancelRequested = $true; $lblStatus.Text = (Get-LocText "StatusStopping") }
        $e.Cancel = $true; return
    }
    $script:SaveDelayTimer.Stop(); $script:SavePending = $false
    Save-Config
})

$form.Add_Shown({
    Clear-DialogTextSelection $form $btnAction
    Invoke-ScanFolderTypes
})

# ==============================================================================
# Combined Action Button (Start / Stop), Confirmation & Execution Loop
# ==============================================================================
$btnAction.Add_Click({
    if ($script:IsRunning) {
        $script:CancelRequested = $true
        $lblStatus.Text = (Get-LocText "StatusStopping")
        return
    }

    $sourceDir = Get-CurrentSourcePath
    $targetRoot = Get-CurrentTargetPath

    if (-not (Test-ValidDirectoryPath $sourceDir) -or (-not (Test-Path -LiteralPath $sourceDir -PathType Container))) {
        [System.Windows.Forms.MessageBox]::Show((Get-LocText "ErrInvalidSource"), (Get-LocText "ErrorTitle"), "OK", "Error"); return
    }

    $isRenameOnly   = $rdoRenameOnly.Checked
    $isMove         = $rdoMove.Checked
    $useRatioPrefix = ($isRenameOnly -or $chkPrefixRatio.Checked)
    $eachSubMode    = ($rdoDestEachSub.Checked -and (-not $isRenameOnly))
    $noSubMode      = ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked -and (-not $isRenameOnly))

    if (-not $eachSubMode -and (-not $isRenameOnly)) {
        if (-not (Test-ValidDirectoryPath $targetRoot)) {
            [System.Windows.Forms.MessageBox]::Show((Get-LocText "ErrInvalidTarget"), (Get-LocText "ErrorTitle"), "OK", "Error"); return
        }

        if ($noSubMode -and $sourceDir.TrimEnd('\').Equals($targetRoot.TrimEnd('\'), [System.StringComparison]::OrdinalIgnoreCase)) {
            [System.Windows.Forms.MessageBox]::Show((Get-LocText "ErrSameFolderNoSub"), (Get-LocText "WarningTitle"), "OK", "Warning"); return
        }

        if ($noSubMode -and (Test-IsDriveRoot $targetRoot)) {
            $newSub = Show-CreateSubfolderDialog $form $targetRoot
            if ([string]::IsNullOrWhiteSpace($newSub)) { return }
            $targetRoot = Join-Path $targetRoot $newSub
            Set-PathBoxDisplay $targetRoot $false
            Refresh-FolderUI
        }
    }

    $activeRules = @()
    $skipDimCheck = $false
    if (-not $isRenameOnly) {
        $activeRules = @($script:Rules | Where-Object { $_.Active })
        if ($activeRules.Count -eq 0) { [System.Windows.Forms.MessageBox]::Show((Get-LocText "ErrNoActiveRule"), (Get-LocText "ErrorTitle"), "OK", "Error"); return }
        if (-not $noSubMode) {
            foreach ($ar in $activeRules) { if (-not (Test-ValidFolderName $ar.TargetFolder)) { [System.Windows.Forms.MessageBox]::Show((Get-LocText "ErrRuleInvalidFolder" $ar.Name), (Get-LocText "ErrorTitle"), "OK", "Error"); return } }
        }

        $allRulesAct = @($activeRules | Where-Object { Test-IsAllRatiosRule $_ })
        if ($allRulesAct.Count -gt 0 -and $activeRules.Count -gt 1) {
            [System.Windows.Forms.MessageBox]::Show((Get-LocText "ErrAllRatiosWithOthers"), (Get-LocText "ErrorTitle"), "OK", "Error"); return
        }
        $skipDimCheck = ($allRulesAct.Count -eq 1 -and (-not $useRatioPrefix))
    }

    $incSub = ($chkSubfolders.Checked -or $eachSubMode)
    $scanKey = "$sourceDir|$incSub|$eachSubMode|$isRenameOnly"
    if ($scanKey -ne $script:LastScannedKey) { Invoke-ScanFolderTypes; return }

    if ($script:TypeCheckBoxes.Count -eq 0) {
        [System.Windows.Forms.MessageBox]::Show((Get-LocText "ErrNoSupportedPhotos"), (Get-LocText "DoneTitle"), "OK", "Information"); return
    }
    $allowedExts = @($script:TypeCheckBoxes | Where-Object { $_.Checked } | ForEach-Object { [string]$_.Tag })
    if ($allowedExts.Count -eq 0) {
        [System.Windows.Forms.MessageBox]::Show((Get-LocText "ErrNoTypeChecked"), (Get-LocText "WarningTitle"), "OK", "Warning"); return
    }

    if (-not $skipDimCheck) {
        $missingCodecs = Get-MissingCodecsForExts $allowedExts
        if ($missingCodecs.Count -gt 0) {
            if (-not (Show-CodecsDialog $form $missingCodecs $true)) { return }
        }
    }

    $script:SaveDelayTimer.Stop(); $script:SavePending = $false; Save-Config
    if (Test-Path -LiteralPath $LogPath) { try { Remove-Item -LiteralPath $LogPath -Force } catch {} }

    $script:CancelRequested = $false; Set-RunningUI $true
    try {
        $lblStatus.Text = (Get-LocText "StatusSearching"); $progressBar.Value = 0; [System.Windows.Forms.Application]::DoEvents()
        $skipPaths = if ($isRenameOnly) { @() } else { Get-SkipTargetPaths $targetRoot }

        $imageFiles = @()
        $opt = if ($incSub) { [System.IO.SearchOption]::AllDirectories } else { [System.IO.SearchOption]::TopDirectoryOnly }
        try {
            $enum = [System.IO.Directory]::EnumerateFiles($sourceDir, "*.*", $opt)
            foreach ($filePath in $enum) {
                $ext = [System.IO.Path]::GetExtension($filePath).ToLowerInvariant()
                if ($allowedExts -contains $ext) {
                    if ($incSub -and $skipPaths.Count -gt 0) {
                        $pDir = [System.IO.Path]::GetDirectoryName($filePath)
                        if ($eachSubMode) {
                            $parentLeaf = [System.IO.Path]::GetFileName($pDir).ToLowerInvariant()
                            if ($skipPaths -contains $parentLeaf) { continue }
                        } else {
                            $dirNorm = ($pDir.TrimEnd('\') + '\').ToLowerInvariant()
                            $skipIt = $false
                            foreach ($sp in $skipPaths) { if ($dirNorm.StartsWith($sp)) { $skipIt = $true; break } }
                            if ($skipIt) { continue }
                        }
                    }
                    $imageFiles += [System.IO.FileInfo]::new($filePath)
                }
            }
        } catch {
            Write-ErrorLog "File enumeration error: $($_.Exception.Message)"
        }

        if ($imageFiles.Count -eq 0) { [System.Windows.Forms.MessageBox]::Show((Get-LocText "ErrNoFilesForTypes"), (Get-LocText "DoneTitle"), "OK", "Information"); return }

        $progressBar.Maximum = $imageFiles.Count; $progressBar.Value = 0
        $rawPlan = New-Object System.Collections.Generic.List[object]
        $changedPrefixItems = New-Object System.Collections.Generic.List[object]
        $gapPhotos = New-Object System.Collections.Generic.List[object]
        $overlapPhotos = New-Object System.Collections.Generic.List[object]
        $errCnt = 0; $alreadyOkCnt = 0

        for ($idx = 0; $idx -lt $imageFiles.Count; $idx++) {
            [System.Windows.Forms.Application]::DoEvents()
            if ($script:CancelRequested) { break }
            $file = $imageFiles[$idx]; $progressBar.Value = $idx + 1

            $chosen = $null; $ratio = 0.0
            if ($skipDimCheck) {
                $lblStatus.Text = (Get-LocText "StatusPreparing" ($idx+1) $imageFiles.Count $file.Name)
                $chosen = $activeRules[0]
            } else {
                $lblStatus.Text = (Get-LocText "StatusAnalyzing" ($idx+1) $imageFiles.Count $file.Name)
                try {
                    $dims = Get-ImageDimensions $file.FullName $file.Extension.ToLowerInvariant()
                    $w = $dims[0]; $h = $dims[1]
                } catch { $errCnt++; Write-ErrorLog "Read error '$($file.FullName)': $($_.Exception.Message)"; continue }

                if ($w -le 0 -or $h -le 0) { $errCnt++; Write-ErrorLog "Invalid image dimensions '$($file.FullName)'"; continue }
                $ratio = [Math]::Max($w, $h) / [Math]::Min($w, $h)

                if (-not $isRenameOnly) {
                    $matches = @($activeRules | Where-Object { Test-RuleMatch $_ $ratio })
                    if ($matches.Count -eq 0) { $gapPhotos.Add([PSCustomObject]@{ Name=$file.Name; Ratio=$ratio; Dim="$([int]$w)x$([int]$h)" }); continue }
                    $chosen = $matches[0]
                    if ($matches.Count -gt 1) {
                        $overlapPhotos.Add([PSCustomObject]@{ Name=$file.Name; Ratio=$ratio; Dim="$([int]$w)x$([int]$h)"; Rules=(($matches|ForEach-Object{$_.Name}) -join " + "); DestFolder=$(if($noSubMode){ Get-LocText "LabelDirect" }else{$chosen.TargetFolder.Trim()}) })
                    }
                }
            }

            $targetFileName = $file.Name
            $changedPrefixInfo = $null
            if ($useRatioPrefix) {
                $newPrefix = Format-RatioPrefix $ratio
                $split = Split-RatioPrefix $file.Name
                if ($split.HasPrefix) {
                    if ($split.Prefix -eq $newPrefix) {
                        $targetFileName = $file.Name
                    } else {
                        $targetFileName = $newPrefix + $split.RestName
                        $changedPrefixInfo = [PSCustomObject]@{ OldName=$file.Name; NewName=$targetFileName; OldPrefix=$split.Prefix; NewPrefix=$newPrefix; RestName=$split.RestName }
                        [void]$changedPrefixItems.Add($changedPrefixInfo)
                    }
                } else {
                    $targetFileName = $newPrefix + $file.Name
                }
            }

            if ($isRenameOnly) {
                $tfn = (Get-LocText "LabelCurrentFolder")
                $destDir = $file.DirectoryName
            } else {
                $tfn = $chosen.TargetFolder.Trim()
                $destDir = if ($eachSubMode) {
                    Join-Path $file.DirectoryName $tfn
                } elseif ($noSubMode) {
                    $targetRoot
                } else {
                    Join-Path $targetRoot $tfn
                }
            }
            $destPath = Join-Path $destDir $targetFileName

            if ($destPath.Length -ge 259) {
                $errCnt++; Write-ErrorLog "Target path too long ($($destPath.Length) chars): '$destPath'"; continue
            }
            if ($file.FullName.Equals($destPath, [System.StringComparison]::OrdinalIgnoreCase)) {
                $alreadyOkCnt++
                continue
            }

            $rawPlan.Add([PSCustomObject]@{ SourceFile=$file; TargetFolderName=$tfn; DestDir=$destDir; DestPath=$destPath; TargetFileName=$targetFileName; ChangedPrefixInfo=$changedPrefixInfo })
        }

        if ($script:CancelRequested) { $lblStatus.Text = (Get-LocText "StatusStoppedBeforeExec"); return }

        if ($rawPlan.Count -eq 0) {
            if ($errCnt -gt 0) {
                $sbErrOnly = New-Object System.Text.StringBuilder
                [void]$sbErrOnly.AppendLine((Get-LocText "ErrAnalysisNothingPlanned"))
                [void]$sbErrOnly.AppendLine((Get-LocText "StatFilesFound" $imageFiles.Count))
                [void]$sbErrOnly.AppendLine((Get-LocText "StatReadErrors" $errCnt))
                if ($gapPhotos.Count -gt 0) { [void]$sbErrOnly.AppendLine((Get-LocText "StatOutOfRules" $gapPhotos.Count)) }
                [void]$sbErrOnly.AppendLine((Get-LocText "ErrCheckCodecsOrLog"))
                $lblStatus.Text = (Get-LocText "StatusAnalysisErr" $imageFiles.Count $errCnt $gapPhotos.Count)
                Show-SummaryDialog $form $sbErrOnly.ToString() $errCnt $false (Get-LocText "ErrAnalysisFailedTitle")
            } elseif ($isRenameOnly -and $alreadyOkCnt -gt 0) {
                [System.Windows.Forms.MessageBox]::Show((Get-LocText "RenameAllAlreadyOk" $alreadyOkCnt), (Get-LocText "DoneTitle"), "OK", "Information")
                $lblStatus.Text = (Get-LocText "StatusAllAlreadyOk" $imageFiles.Count $alreadyOkCnt)
            } else {
                $msgEmpty = (Get-LocText "MsgNoMatches")
                if ($gapPhotos.Count -gt 0) { $msgEmpty += (Get-LocText "MsgOutOfRulesKept" $gapPhotos.Count) }
                [System.Windows.Forms.MessageBox]::Show($msgEmpty, (Get-LocText "DoneTitle"), "OK", "Information")
                $lblStatus.Text = (Get-LocText "StatusDoneZero" $imageFiles.Count $gapPhotos.Count)
            }
            return
        }

        $prefixAct = "Replace"
        if ($changedPrefixItems.Count -gt 0) {
            $prefixAct = Show-ChangedPrefixDialog $form $changedPrefixItems
            if ($prefixAct -eq "Cancel") { $lblStatus.Text = (Get-LocText "StatusCanceledUser"); return }
        }

        $plan = New-Object System.Collections.Generic.List[object]
        $dups = New-Object System.Collections.Generic.List[object]
        $planned = @{}

        foreach ($rp in $rawPlan) {
            if ($prefixAct -eq "Keep" -and $null -ne $rp.ChangedPrefixInfo) {
                $rp.TargetFileName = $rp.SourceFile.Name
                $rp.DestPath = Join-Path $rp.DestDir $rp.SourceFile.Name
                if ($rp.SourceFile.FullName.Equals($rp.DestPath, [System.StringComparison]::OrdinalIgnoreCase)) {
                    $alreadyOkCnt++
                    continue
                }
            }

            $dk = $rp.DestPath.ToLowerInvariant(); $exDisk = Test-Path -LiteralPath $rp.DestPath; $exBatch = $planned.ContainsKey($dk)
            if ($exDisk -or $exBatch) {
                $reasonTxt = if ($exDisk) { Get-LocText "DupReasonDisk" } else { Get-LocText "DupReasonBatch" }
                $dups.Add([PSCustomObject]@{ SourceName=$rp.TargetFileName; TargetFolderName=$rp.TargetFolderName; Reason=$reasonTxt })
            }
            $planned[$dk] = $true
            $plan.Add($rp)
        }

        if ($plan.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show((Get-LocText "MsgNothingLeftAfterKeep"), (Get-LocText "DoneTitle"), "OK", "Information")
            $lblStatus.Text = (Get-LocText "StatusNothingToDo")
            return
        }

        $dupAct = "Rename"
        if ($dups.Count -gt 0) {
            $dupAct = Show-DuplicateDialog $form $dups
            if ($dupAct -eq "Cancel") { $lblStatus.Text = (Get-LocText "StatusCanceledUser"); return }
        }

        # --- Confirmation Before Execution ---
        $planByFolder = @{}
        foreach ($p in $plan) {
            $key = if ($isRenameOnly) { Get-LocText "PlanCatCurrentFolder" } elseif ($eachSubMode) { Get-LocText "PlanCatEachSubSuffix" $p.TargetFolderName } else { $p.TargetFolderName }
            if (-not $planByFolder.ContainsKey($key)) { $planByFolder[$key] = 0 }
            $planByFolder[$key]++
        }

        $modeActionText = if ($isRenameOnly) { Get-LocText "ModeExecRename" } elseif ($isMove) { Get-LocText "ModeExecMove" } else { Get-LocText "ModeExecCopy" }
        $sbConfirm = New-Object System.Text.StringBuilder
        [void]$sbConfirm.AppendLine((Get-LocText "ConfirmIntro"))
        [void]$sbConfirm.AppendLine((Get-LocText "ConfirmModeLine" $modeActionText))
        [void]$sbConfirm.AppendLine((Get-LocText "ConfirmSourceLine" (Format-ShortPath $sourceDir 70)))
        if ($isRenameOnly) {
            [void]$sbConfirm.AppendLine((Get-LocText "ConfirmTargetRename"))
        } elseif ($eachSubMode) {
            [void]$sbConfirm.AppendLine((Get-LocText "ConfirmTargetEachSub"))
        } else {
            [void]$sbConfirm.AppendLine((Get-LocText "ConfirmTargetLine" (Format-ShortPath $targetRoot 70)))
        }
        if ($useRatioPrefix -and (-not $isRenameOnly)) {
            [void]$sbConfirm.AppendLine((Get-LocText "ConfirmPrefixLine"))
        }
        [void]$sbConfirm.AppendLine((Get-LocText "ConfirmCountLine" $plan.Count))
        [void]$sbConfirm.AppendLine((Get-LocText "ConfirmBreakdown"))
        foreach ($k in ($planByFolder.Keys | Sort-Object)) {
            [void]$sbConfirm.AppendLine("  • $k : $($planByFolder[$k])")
        }
        if ($alreadyOkCnt -gt 0) {
            [void]$sbConfirm.AppendLine((Get-LocText "ConfirmAlreadyOk" $alreadyOkCnt))
        }
        if ($gapPhotos.Count -gt 0) {
            [void]$sbConfirm.AppendLine((Get-LocText "ConfirmOutOfRules" $gapPhotos.Count))
        }
        if ($dups.Count -gt 0) {
            [void]$sbConfirm.AppendLine((Get-LocText "ConfirmDuplicates" $dups.Count $dupAct))
        }
        [void]$sbConfirm.AppendLine((Get-LocText "ConfirmQuestion" $modeActionText))

        $dlgConfirm = New-Object System.Windows.Forms.Form -Property @{
            Text=(Get-LocText "ConfirmTitle"); Size="660,450"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
            BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
        }
        try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($dlgConfirm.Handle, 20, [ref]$useDark, 4) } catch {}

        $txtConfirm = New-Object System.Windows.Forms.TextBox -Property @{
            Location="15,15"; Size="615,335"; Multiline=$true; ReadOnly=$true; ScrollBars="Both"; WordWrap=$false; TabStop=$false
            BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary; Text=$sbConfirm.ToString()
        }
        $btnProceed = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnProceed"); Location="375,365"; Size="130,34"; FlatStyle="Flat"; DialogResult="OK"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText }
        $btnProceed.FlatAppearance.BorderSize = 0
        $btnCancelExec = New-Object System.Windows.Forms.Button -Property @{ Text=(Get-LocText "BtnCancel"); Location="515,365"; Size="115,34"; FlatStyle="Flat"; DialogResult="Cancel"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
        $btnCancelExec.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $dlgConfirm.Controls.AddRange(@($txtConfirm, $btnProceed, $btnCancelExec))
        $dlgConfirm.AcceptButton = $btnProceed; $dlgConfirm.CancelButton = $btnCancelExec
        $dlgConfirm.Add_Shown({ Clear-DialogTextSelection $dlgConfirm $btnProceed })

        $confirmRes = $dlgConfirm.ShowDialog($form)
        $dlgConfirm.Dispose()
        if ($confirmRes -ne [System.Windows.Forms.DialogResult]::OK) {
            $lblStatus.Text = (Get-LocText "StatusCanceledBeforeExec")
            return
        }

        if ([string]::IsNullOrWhiteSpace($script:UndoPath)) { $script:UndoPath = Join-Path $ScriptDir "last_action.json" }
        $createdDirs = New-Object System.Collections.Generic.List[string]
        $executedOps = New-Object System.Collections.Generic.List[object]
        $actionTimestamp = (Get-Date).ToString("dd.MM.yyyy HH:mm:ss")

        $progressBar.Maximum = [Math]::Max(1, $plan.Count); $progressBar.Value = 0
        $counts = @{}; $procCnt = 0; $skipDup = 0; $renDup = 0
        $isMoveOrRename = ($isMove -or $isRenameOnly)
        $progVerb = if ($isRenameOnly) { Get-LocText "ProgRenaming" } elseif ($isMove) { Get-LocText "ProgMoving" } else { Get-LocText "ProgCopying" }

        for ($idx = 0; $idx -lt $plan.Count; $idx++) {
            [System.Windows.Forms.Application]::DoEvents()
            if ($script:CancelRequested) { break }
            $it = $plan[$idx]
            $lblStatus.Text = "$progVerb ($($idx+1) / $($plan.Count)): $($it.SourceFile.Name)"
            $progressBar.Value = $idx + 1

            $finalDest = $it.DestPath; $ex = Test-Path -LiteralPath $finalDest
            if ($ex) { if ($dupAct -eq "Skip") { $skipDup++; continue } elseif ($dupAct -eq "Rename") { $finalDest = Get-UniqueFilePath $finalDest; $renDup++ } }

            try {
                if (-not [System.IO.Directory]::Exists($it.DestDir)) {
                    if (-not $eachSubMode -and (-not $isRenameOnly) -and (-not [System.IO.Directory]::Exists($targetRoot)) -and ($createdDirs -notcontains $targetRoot)) {
                        [void][System.IO.Directory]::CreateDirectory($targetRoot)
                        [void]$createdDirs.Add($targetRoot)
                    }
                    if (-not [System.IO.Directory]::Exists($it.DestDir) -and ($createdDirs -notcontains $it.DestDir)) {
                        [void][System.IO.Directory]::CreateDirectory($it.DestDir)
                        [void]$createdDirs.Add($it.DestDir)
                    }
                }

                $wasOverwritten = ($ex -and $dupAct -eq "Overwrite")
                if ($isMoveOrRename) {
                    if ($wasOverwritten) { Move-Item -LiteralPath $it.SourceFile.FullName -Destination $finalDest -Force } else { Move-Item -LiteralPath $it.SourceFile.FullName -Destination $finalDest }
                } else {
                    if ($wasOverwritten) { Copy-Item -LiteralPath $it.SourceFile.FullName -Destination $finalDest -Force } else { Copy-Item -LiteralPath $it.SourceFile.FullName -Destination $finalDest }
                }
                $destInfo = [System.IO.FileInfo]::new($finalDest)
                [void]$executedOps.Add([PSCustomObject]@{
                    Source=$it.SourceFile.FullName; Destination=$finalDest; Overwritten=$wasOverwritten
                    DestSize=$destInfo.Length; DestTicks=$destInfo.LastWriteTimeUtc.Ticks
                })
                $procCnt++

                $cntKey = if ($isRenameOnly) { Get-LocText "CountKeyRenamed" } elseif ($eachSubMode) { Get-LocText "CountKeyInSubfolders" $it.TargetFolderName } else { $it.TargetFolderName }
                if (-not $counts.ContainsKey($cntKey)) { $counts[$cntKey]=0 }; $counts[$cntKey]++
            } catch { $errCnt++; Write-ErrorLog "Processing error '$($it.SourceFile.FullName)' -> '$finalDest': $($_.Exception.Message)" }
        }

        $undoSaved = $false
        if ($executedOps.Count -gt 0 -or $createdDirs.Count -gt 0) {
            try {
                $opsData = @($executedOps | ForEach-Object { [ordered]@{ Source=[string]$_.Source; Destination=[string]$_.Destination; Overwritten=[bool]$_.Overwritten; DestSize=[long]$_.DestSize; DestTicks=[long]$_.DestTicks } })
                $dirsData = @($createdDirs | ForEach-Object { [string]$_ })
                $undoObj = [ordered]@{
                    Timestamp      = [string]$actionTimestamp
                    Mode           = $(if ($isRenameOnly) { "Rename" } elseif ($isMove) { "Move" } else { "Copy" })
                    SourceDir      = [string]$sourceDir
                    TargetRoot     = [string]$targetRoot
                    CreatedFolders = $dirsData
                    Operations     = $opsData
                }
                $undoJson = $undoObj | ConvertTo-Json -Depth 5
                Set-Content -LiteralPath ([string]$script:UndoPath) -Value $undoJson -Encoding UTF8
                $undoSaved = $true
            } catch {
                $errCnt++
                Write-ErrorLog "Failed to save Undo history to '$($script:UndoPath)': $($_.Exception.Message)"
            }
        }

        $sb = New-Object System.Text.StringBuilder
        $hdrMsg = if ($script:CancelRequested) { Get-LocText "SumStopped" }
                  elseif ($errCnt -gt 0) { if ($isRenameOnly) { Get-LocText "SumRenameErrs" } else { Get-LocText "SumSortErrs" } }
                  else { if ($isRenameOnly) { Get-LocText "SumRenameDone" } else { Get-LocText "SumSortDone" } }
        [void]$sb.AppendLine($hdrMsg)
        $modeLabel = if ($isRenameOnly) { Get-LocText "ModeRenameLabel" } elseif ($isMove) { Get-LocText "ModeMoveLabel" } else { Get-LocText "ModeCopyLabel" }
        $skipSuffix = if ($skipDimCheck) { Get-LocText "SumSkipDimSuffix" } else { "" }
        [void]$sb.AppendLine((Get-LocText "SumModeLine" $modeLabel $skipSuffix))
        [void]$sb.AppendLine((Get-LocText "StatFilesFound" $imageFiles.Count))
        [void]$sb.AppendLine((Get-LocText "SumProcessed" $procCnt))
        if ($alreadyOkCnt -gt 0)    { [void]$sb.AppendLine((Get-LocText "ConfirmAlreadyOk" $alreadyOkCnt).TrimStart("`r", "`n")) }
        if ($skipDup -gt 0)         { [void]$sb.AppendLine((Get-LocText "SumSkippedDup" $skipDup)) }
        if ($renDup -gt 0)          { [void]$sb.AppendLine((Get-LocText "SumRenamedDup" $renDup)) }
        if ($gapPhotos.Count -gt 0) { [void]$sb.AppendLine((Get-LocText "StatOutOfRules" $gapPhotos.Count)) }
        if ($errCnt -gt 0)          { [void]$sb.AppendLine((Get-LocText "SumReadProcErr" $errCnt)) }
        if ($counts.Count -gt 0) {
            [void]$sb.AppendLine("")
            [void]$sb.AppendLine((Get-LocText "ConfirmBreakdown"))
            foreach ($k in ($counts.Keys | Sort-Object)) {
                [void]$sb.AppendLine("  • $k : $($counts[$k])")
            }
        }

        $hasRunAnom = ($gapPhotos.Count -gt 0 -or $overlapPhotos.Count -gt 0)
        if ($gapPhotos.Count -gt 0) {
            [void]$sb.AppendLine((Get-LocText "SumOutOfRulesHdr" $gapPhotos.Count))
            foreach ($gp in $gapPhotos) { [void]$sb.AppendLine((Get-LocText "SumOutOfRulesItem" $gp.Name $gp.Dim (Format-Num $gp.Ratio))) }
        }
        if ($overlapPhotos.Count -gt 0) {
            [void]$sb.AppendLine((Get-LocText "SumOverlapsHdr" $overlapPhotos.Count))
            foreach ($op in $overlapPhotos) { [void]$sb.AppendLine((Get-LocText "SumOverlapsItem" $op.Name $op.Dim (Format-Num $op.Ratio) $op.Rules $op.DestFolder)) }
        }
        if ($undoSaved) { [void]$sb.AppendLine((Get-LocText "SumUndoSaved")) }
        if ($errCnt -gt 0) { [void]$sb.AppendLine((Get-LocText "SumErrorsLogged" $errCnt)) }

        $lblStatus.Text = (Get-LocText "StatusFinal" $procCnt $gapPhotos.Count $overlapPhotos.Count $errCnt)
        $sumTitle = if ($isRenameOnly -and $errCnt -eq 0) { Get-LocText "SumTitleRenameOk" } else { "" }
        Show-SummaryDialog $form $sb.ToString() $errCnt $hasRunAnom $sumTitle
    } finally { Set-RunningUI $false }
})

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
}