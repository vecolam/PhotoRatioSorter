# Photo Ratio Sorter - Paths, folder scan, rules table, settings file, second-start handover, button events
# Loaded by PhotoRatioSorter.ps1 (dot-sourced, shares its variables). Do not run on its own.

# ==============================================================================
# Small helpers
# ==============================================================================
# Runs a step after the current event has finished (e.g. opening a dialog from a dropdown selection).
# Parameters go through $script:PendingAction, because closures cannot see this script's functions.
$script:PendingAction = $null
$deferTimer = New-Object System.Windows.Forms.Timer -Property @{ Interval = 1 }
$deferTimer.Add_Tick({
    $deferTimer.Stop()
    $pa = $script:PendingAction; $script:PendingAction = $null
    if ($null -eq $pa) { return }
    switch ($pa.Kind) {
        "NewFolder"    { Invoke-NewFolderForRule $pa.Rule }
        "RenameFolder" { Invoke-RenameFolder $pa.Folder }
        "CleanFolders" { Remove-UnusedPoolFolders }
        "Source"       { Set-SourceFolder $pa.Path }
        "PickTarget"   { Select-TargetFolder }
    }
})
function Invoke-Later($Action) { $script:PendingAction = $Action; $deferTimer.Stop(); $deferTimer.Start() }

# Colors for merged folders (2+ rules into one folder): the same color marks the rows, the folder name and the legend
$script:MergedPalette = if ($script:Theme.IsDark) {
    @($script:Theme.MergedText, [System.Drawing.Color]::FromArgb(192,132,252), [System.Drawing.Color]::FromArgb(45,212,191), [System.Drawing.Color]::FromArgb(244,114,182))
} else {
    @($script:Theme.MergedText, [System.Drawing.Color]::FromArgb(124,58,237), [System.Drawing.Color]::FromArgb(13,148,136), [System.Drawing.Color]::FromArgb(219,39,119))
}
$script:MergedColors = @{}     # folder name -> color (only merged folders)
$script:MergedGroups = @()     # @{ Folder; Rules; Color }
$script:FontRow      = New-Object System.Drawing.Font("Segoe UI", 9)
$script:FontRowBold  = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Bold)
$script:FontRowItal  = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Italic)
$script:RecentFolders = New-Object System.Collections.Generic.List[string]

# ==============================================================================
# Path Management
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

function Set-PathBoxDisplay([string]$FullPath, [bool]$IsSource, [bool]$StoreTarget = $true) {
    $clean = if ($null -eq $FullPath) { "" } else { $FullPath.Trim() }
    $script:IsFormattingPath = $true
    try {
        if ($IsSource) {
            $script:SourcePathFull = $clean
            $txtSource.Text = if ($txtSource.Focused) { $clean } else { Format-ShortPath $clean 34 }
            $toolTip.SetToolTip($txtSource, $(if ($clean) { $clean } else { Get-LocText "TipSourceDrop" }))
        } else {
            if ($StoreTarget) { $script:TargetPathFull = $clean }
            $txtTarget.Text = if ($txtTarget.Focused) { $clean } else { Format-ShortPath $clean 34 }
            $toolTip.SetToolTip($txtTarget, $clean)
        }
    } finally { $script:IsFormattingPath = $false }
}

# One place for "a new working folder was chosen" (Browse, recent list, drag & drop, second start)
function Set-SourceFolder([string]$Path) {
    Set-PathBoxDisplay $Path $true
    Update-TargetPathUI; Invoke-ScanFolderTypes; Refresh-FolderUI; Request-DelayedSaveConfig
}

function Add-RecentFolder([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { return }
    $p = $Path.TrimEnd('\'); if ($p -match '^[A-Za-z]:$') { $p += '\' }
    for ($i = $script:RecentFolders.Count - 1; $i -ge 0; $i--) {
        if ($script:RecentFolders[$i].TrimEnd('\').Equals($p.TrimEnd('\'), [System.StringComparison]::OrdinalIgnoreCase)) { $script:RecentFolders.RemoveAt($i) }
    }
    $script:RecentFolders.Insert(0, $p)
    while ($script:RecentFolders.Count -gt 10) { $script:RecentFolders.RemoveAt($script:RecentFolders.Count - 1) }
}

# A folder dropped on the window: the working folder, or the target when dropped on the target box.
# A dropped file means its folder.
function Get-DroppedFolder($E) {
    try {
        if (-not $E.Data.GetDataPresent([System.Windows.Forms.DataFormats]::FileDrop)) { return $null }
        $arr = @($E.Data.GetData([System.Windows.Forms.DataFormats]::FileDrop))
        if ($arr.Count -eq 0) { return $null }
        $p = [string]$arr[0]
        if ([System.IO.Directory]::Exists($p)) { return $p }
        if ([System.IO.File]::Exists($p)) { return [System.IO.Path]::GetDirectoryName($p) }
    } catch {}
    return $null
}
$script:DragEnterHandler = {
    param($s, $e)
    if ($script:IsRunning) { return }
    if ($null -ne (Get-DroppedFolder $e)) { $e.Effect = [System.Windows.Forms.DragDropEffects]::Copy }
}
$script:DragDropHandler = {
    param($s, $e)
    if ($script:IsRunning) { return }
    $p = Get-DroppedFolder $e
    if ($null -eq $p) { return }
    if (($s -eq $txtTarget -or $s -eq $fldTarget -or $s -eq $btnBrowseTarget -or $s -eq $chkNoSubfolders) -and $rdoDestCustom.Checked -and (-not $rdoRenameOnly.Checked)) {
        Set-PathBoxDisplay $p $false; Refresh-FolderUI; Request-DelayedSaveConfig
    } else {
        Set-SourceFolder $p
    }
    try { [void][Win32Dwm]::SetForegroundWindow($form.Handle) } catch {}
}
function Enable-FolderDrop($Ctrl) {
    if (-not $Ctrl.AllowDrop) {
        try { $Ctrl.AllowDrop = $true; $Ctrl.Add_DragEnter($script:DragEnterHandler); $Ctrl.Add_DragDrop($script:DragDropHandler) } catch {}
    }
    foreach ($c in $Ctrl.Controls) { Enable-FolderDrop $c }
}

function Update-UndoButton {
    if ([string]::IsNullOrWhiteSpace($script:UndoPath)) { $script:UndoPath = $UndoPath }
    $hasUndo = $false; $label = (Get-LocText "BtnUndo")
    if (Test-Path -LiteralPath $script:UndoPath) {
        try {
            $rawUndo = Get-Content -LiteralPath $script:UndoPath -Raw -Encoding UTF8
            if (-not [string]::IsNullOrWhiteSpace($rawUndo)) {
                $u = $rawUndo | ConvertFrom-Json
                $opsCnt = if ($null -ne $u.Operations) { @($u.Operations).Count } else { 0 }
                $photoCnt = @($u.Operations | Where-Object { $null -ne $_ -and [string]$_.Destination -notmatch '\.xmp$' }).Count   # .xmp files are not photos
                $dirCnt = if ($null -ne $u.CreatedFolders) { @($u.CreatedFolders).Count } else { 0 }
                if ($null -ne $u -and ($opsCnt -gt 0 -or $dirCnt -gt 0)) {
                    $hasUndo = $true
                    # "Undo: move 11.12. 22:12 (6 photos)" - the user sees what the button would undo
                    $whenTxt = [string]$u.Timestamp
                    $dt = [datetime]::MinValue
                    if ([datetime]::TryParseExact($whenTxt, "dd.MM.yyyy HH:mm:ss", $InvCulture, [System.Globalization.DateTimeStyles]::None, [ref]$dt)) { $whenTxt = $dt.ToString("d.M. HH:mm", $InvCulture) }
                    $whatKey = switch ([string]$u.Mode) { "Move" { "UndoWhatMove" } "Rename" { "UndoWhatRename" } default { "UndoWhatCopy" } }
                    $label = Get-LocText "BtnUndoDetail" (Get-LocText $whatKey) $whenTxt (Format-PhotoCount $(if ($photoCnt -gt 0) { $photoCnt } else { $opsCnt }))
                }
            }
        } catch {
            Write-ErrorLog "Failed to read Undo history ('$($script:UndoPath)'): $($_.Exception.Message)"
        }
    }
    $btnUndo.Text = $label
    $btnUndo.Enabled = ($hasUndo -and (-not $script:IsRunning)); $btnUndo.Visible = $hasUndo
}

# Folders with already sorted photos are not sorted again: @{ Root; Pattern } - a folder is skipped when its path
# relative to Root matches Pattern. Only whole level paths count: with "ratio, then month" the photos lying
# directly in "Panorama" are still sorted into months. $null = nothing to skip.
function Get-SkipFilter([string]$SourceDir, [string]$TargetRoot) {
    if ($rdoRenameOnly.Checked) { return $null }
    $each = $rdoDestEachSub.Checked
    if (-not $each -and [string]::IsNullOrWhiteSpace($TargetRoot)) { return $null }
    if ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked) { return @{ Root=$TargetRoot.TrimEnd('\'); Pattern='^' } }

    $levels = @()
    foreach ($lv in (Get-ActiveSortLevels)) {
        switch ($lv) {
            "ratio" {
                $names = @($script:Rules | Where-Object { $_.Active } | ForEach-Object { [regex]::Escape($_.TargetFolder.Trim()) } | Select-Object -Unique)
                if ($names.Count -eq 0) { return $null }
                $levels += "(?:" + ($names -join "|") + ")"
            }
            "date" {
                $rx = switch ($script:DateFormat) { "y" { '\d{4}' } "m" { '\d{4}-\d\d' } "d" { '\d{4}-\d\d-\d\d' } "yd" { '\d{4}\\\d{4}-\d\d-\d\d' } default { '\d{4}\\\d{4}-\d\d' } }
                $levels += "(?:$rx|" + [regex]::Escape((Get-LocText "FolderNoDate")) + ")"
            }
            "orientation" { $levels += "(?:" + ((@("Portrait", "Landscape", "Square") | ForEach-Object { [regex]::Escape((Get-LocText "Folder$_")) }) -join "|") + ")" }
            "type" { $levels += "(?:" + (($SupportedExtensions | ForEach-Object { [regex]::Escape($_.TrimStart('.').ToUpperInvariant()) }) -join "|") + ")" }
        }
    }
    $p = $levels -join '\\'
    if ($each) { return @{ Root=$SourceDir.TrimEnd('\'); Pattern="(?:^|\\)$p$" } }
    return @{ Root=$TargetRoot.TrimEnd('\'); Pattern="^$p(?:\\|$)" }
}

# Self-contained: also used by the background scan
function Test-SkipDir([string]$Dir, $Filter) {
    if ($null -eq $Filter) { return $false }
    $d = $Dir.TrimEnd('\'); $root = [string]$Filter.Root
    if ($d.Equals($root, [System.StringComparison]::OrdinalIgnoreCase)) { $rel = "" }
    elseif ($d.StartsWith($root + '\', [System.StringComparison]::OrdinalIgnoreCase)) { $rel = $d.Substring($root.Length + 1) }
    else { return $false }
    return [regex]::IsMatch($rel, [string]$Filter.Pattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
}

# Everything that decides which files are found: a different key = the folder must be scanned again
function Get-ScanKey {
    $src = Get-CurrentSourcePath
    $each = ($rdoDestEachSub.Checked -and (-not $rdoRenameOnly.Checked))
    $incSub = ($chkSubfolders.Checked -or $each)
    $key = "$src|$incSub|$each|$($rdoRenameOnly.Checked)"
    if ($incSub) { $flt = Get-SkipFilter $src (Get-CurrentTargetPath); if ($null -ne $flt) { $key += "|$($flt.Root)|$($flt.Pattern)" } }
    return $key
}

# ==============================================================================
# Background folder scan: 1) file types, 2) image sizes and dates (for the counts and the folder preview)
# ==============================================================================
$script:ScanSync = $null
$script:ScanRunspace = $null
$script:ScanTypesShown = $false
$script:ScanQuiet = $false
$script:ScanGroups = $null     # @{ Ext; Ratio (-1 = unreadable); Orient; Date; Count; Name } from the last finished scan
$script:PlanCount = $null

function Show-ScanTypes($ExtCounts) {
    $flpFileTypes.Controls.Clear()
    $script:TypeCheckBoxes = @()
    $total = 0
    if ($null -ne $ExtCounts -and $ExtCounts.Count -gt 0) {
        foreach ($ext in ($ExtCounts.Keys | Sort-Object)) {
            $cnt = $ExtCounts[$ext]; $total += $cnt
            $cb = New-Object System.Windows.Forms.CheckBox -Property @{
                Text="$ext ($cnt)"; Checked=(-not $script:UncheckedExtensions.Contains($ext)); AutoSize=$true; Tag=$ext; Margin="10,6,10,2"
                ForeColor=$script:Theme.TextPrimary
            }
            $cb.Add_CheckedChanged({
                $eTag = [string]$this.Tag
                if ($this.Checked) { [void]$script:UncheckedExtensions.Remove($eTag) }
                else { [void]$script:UncheckedExtensions.Add($eTag) }
                Update-RuleCounts
                Request-DelayedSaveConfig
            })
            $flpFileTypes.Controls.Add($cb)
            $script:TypeCheckBoxes += $cb
        }
    } else {
        $lbl = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "ScanEmptyFlp"); AutoSize=$true; ForeColor=$script:Theme.TextSecondary; Margin="6,6,6,0" }
        $flpFileTypes.Controls.Add($lbl)
    }
    Enable-FolderDrop $flpFileTypes
    return $total
}

$scanAnimTimer = New-Object System.Windows.Forms.Timer -Property @{ Interval = 120 }
$scanAnimTimer.Add_Tick({
    if ($null -eq $script:ScanAsyncResult) { return }
    $sync = $script:ScanSync
    $script:ScanSpinnerIdx = ($script:ScanSpinnerIdx + 1) % $script:SpinnerChars.Count
    $icon = $script:SpinnerChars[$script:ScanSpinnerIdx]

    if ((-not $script:ScanTypesShown) -and $sync.Phase -ge 2) {
        [void](Show-ScanTypes $sync.Counts); $script:ScanTypesShown = $true
    }
    if ($sync.Phase -ge 2 -and $sync.Total -gt 0) {
        if ($progressBar.Style -ne [System.Windows.Forms.ProgressBarStyle]::Continuous) { $progressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Continuous }
        $progressBar.Maximum = [Math]::Max(1, [int]$sync.Total); $progressBar.Value = [Math]::Min([int]$sync.Done, $progressBar.Maximum)
        if (-not $script:ScanQuiet) { $lblStatus.Text = (Get-LocText "ScanMeasuring" $icon $sync.Done $sync.Total) }
    } elseif (-not $script:ScanQuiet) {
        $lblStatus.Text = (Get-LocText "ScanSpinnerTick" $icon)
    }

    if (-not $script:ScanAsyncResult.IsCompleted) { return }
    $scanAnimTimer.Stop()
    $progressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Continuous
    $progressBar.Value = 0; $progressBar.Visible = $false
    try { [void]$script:ScanPowerShell.EndInvoke($script:ScanAsyncResult) } catch { Write-ErrorLog "Async scan error: $($_.Exception.Message)" }
    finally {
        try { $script:ScanPowerShell.Dispose() } catch {}
        try { $script:ScanRunspace.Dispose() } catch {}
        $script:ScanPowerShell = $null; $script:ScanAsyncResult = $null; $script:ScanRunspace = $null
    }

    if (-not $script:ScanTypesShown) { [void](Show-ScanTypes $sync.Counts) }
    $total = 0; if ($null -ne $sync.Counts) { foreach ($v in $sync.Counts.Values) { $total += [int]$v } }
    $script:ScanTypesShown = $true
    if ($null -ne $sync.Cache) { $script:RatioCache = $sync.Cache }
    $script:ScanGroups = $sync.Groups
    if (-not $script:ScanQuiet) {
        # The numbers are in the left column; here only what is not visible there
        $lblStatus.Text = if ($sync.Skipped -gt 0) { Get-LocText "ScanSkippedSorted" $sync.Skipped } else { "" }
    }
    $script:ScanQuiet = $false
    Update-RuleCounts
    # Start was clicked while the file list was outdated: continue automatically after the fresh scan
    if ($script:StartAfterScan -and (-not $script:IsRunning) -and $btnAction.Enabled) {
        $script:StartAfterScan = $false
        $btnAction.PerformClick()
    }
})

function Stop-FolderScan {
    if ($null -ne $script:ScanPowerShell) {
        if ($null -ne $script:ScanSync) { $script:ScanSync.Stop = $true }
        try { $script:ScanPowerShell.Stop() } catch {}
        try { $script:ScanPowerShell.Dispose() } catch {}
        try { $script:ScanRunspace.Dispose() } catch {}
        $script:ScanPowerShell = $null; $script:ScanAsyncResult = $null; $script:ScanRunspace = $null
    }
}

# -Quiet: after sorting/undo the folder is scanned again without replacing the result message in the status line
function Invoke-ScanFolderTypes([switch]$Quiet) {
    $script:StartAfterScan = $false
    Stop-FolderScan
    $scanAnimTimer.Stop()
    $script:ScanQuiet = [bool]$Quiet

    $src = Get-CurrentSourcePath
    $isRenOnly = $rdoRenameOnly.Checked
    $eachSub = ($rdoDestEachSub.Checked -and (-not $isRenOnly))
    $incSub = ($chkSubfolders.Checked -or $eachSub)
    $script:LastScannedKey = Get-ScanKey

    foreach ($oldCb in $script:TypeCheckBoxes) {
        $oldExt = [string]$oldCb.Tag
        if ($oldCb.Checked) { [void]$script:UncheckedExtensions.Remove($oldExt) }
        else { [void]$script:UncheckedExtensions.Add($oldExt) }
    }
    $flpFileTypes.Controls.Clear()
    $script:TypeCheckBoxes = @()
    $script:ScanGroups = $null
    $script:ScanTypesShown = $false

    if ([string]::IsNullOrWhiteSpace($src) -or (-not (Test-Path -LiteralPath $src -PathType Container))) {
        $lbl = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "ScanInvalidPathFlp"); AutoSize=$true; ForeColor=$script:Theme.TextSecondary; Margin="6,6,6,0" }
        $flpFileTypes.Controls.Add($lbl)
        if (-not $Quiet) { $lblStatus.Text = (Get-LocText "StatusReady") }
        $progressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Continuous; $progressBar.Value = 0; $progressBar.Visible = $false
        Update-RuleCounts
        return
    }
    Add-RecentFolder $src

    $lblSpin = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "ScanStartFlp"); AutoSize=$true; ForeColor=$script:Theme.TextSecondary; Margin="6,6,6,0" }
    $flpFileTypes.Controls.Add($lblSpin)
    $progressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Marquee
    $progressBar.MarqueeAnimationSpeed = 30
    $progressBar.Visible = $true

    $skipFilter = if ($incSub) { Get-SkipFilter $src (Get-CurrentTargetPath) } else { $null }
    $fnTexts = @{}
    foreach ($fn in @("Read-ImageInfo", "Get-DateFromName", "Test-SkipDir")) { $fnTexts[$fn] = (Get-Item -LiteralPath "function:$fn").Definition }
    $script:ScanSync = [hashtable]::Synchronized(@{ Phase=1; Total=0; Done=0; Stop=$false; Counts=$null; Groups=$null; Cache=$null; Skipped=0 })

    # WPF image decoders (HEIC, RAW...) want a single-threaded apartment
    $script:ScanRunspace = [runspacefactory]::CreateRunspace()
    $script:ScanRunspace.ApartmentState = [System.Threading.ApartmentState]::STA
    $script:ScanRunspace.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $script:ScanRunspace.Open()
    $script:ScanPowerShell = [powershell]::Create()
    $script:ScanPowerShell.Runspace = $script:ScanRunspace
    $null = $script:ScanPowerShell.AddScript({
        param($sDir, $searchSub, $skipFilter, $validExts, $backupName, $sync, $cache, $stdExts, $fnTexts)
        Add-Type -AssemblyName System.Drawing, PresentationCore, WindowsBase
        foreach ($fn in $fnTexts.Keys) { Set-Item -Path "function:$fn" -Value ([scriptblock]::Create($fnTexts[$fn])) }
        $skipDirs = @{}
        $counts = @{}
        $list = New-Object System.Collections.Generic.List[string]
        try {
            $opt = if ($searchSub) { [System.IO.SearchOption]::AllDirectories } else { [System.IO.SearchOption]::TopDirectoryOnly }
            foreach ($filePath in [System.IO.Directory]::EnumerateFiles($sDir, "*.*", $opt)) {
                if ($sync.Stop) { return }
                $ext = [System.IO.Path]::GetExtension($filePath).ToLowerInvariant()
                if ($validExts -notcontains $ext) { continue }
                if ($searchSub -and $filePath.IndexOf("\$backupName", [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { continue }
                if ($null -ne $skipFilter) {
                    $pDir = [System.IO.Path]::GetDirectoryName($filePath)
                    if (-not $skipDirs.ContainsKey($pDir)) { $skipDirs[$pDir] = (Test-SkipDir $pDir $skipFilter) }
                    if ($skipDirs[$pDir]) { $sync.Skipped++; continue }
                }
                if (-not $counts.ContainsKey($ext)) { $counts[$ext] = 0 }
                $counts[$ext]++
                $list.Add($filePath)
            }
        } catch {}
        $sync.Counts = $counts; $sync.Total = $list.Count; $sync.Phase = 2

        # Only the image header is read; files known from an earlier scan are not read again
        $groups = @{}
        $inv = [System.Globalization.CultureInfo]::InvariantCulture
        foreach ($p in $list) {
            if ($sync.Stop) { return }
            $w = -1.0; $h = -1.0; $date = ""; $ext = [System.IO.Path]::GetExtension($p).ToLowerInvariant(); $name = [System.IO.Path]::GetFileName($p)
            try {
                $fi = [System.IO.FileInfo]::new($p); $len = $fi.Length; $ticks = $fi.LastWriteTimeUtc.Ticks
                $c = $cache[$p]
                if ($null -eq $c -or $c.Len -ne $len -or $c.Ticks -ne $ticks -or $c.W -le 0) {
                    $c = $null
                    $inf = Read-ImageInfo $p ($stdExts -contains $ext)
                    if ($inf.W -gt 0 -and $inf.H -gt 0) { $c = [PSCustomObject]@{ Len=$len; Ticks=$ticks; W=$inf.W; H=$inf.H; Date=$inf.Date }; $cache[$p] = $c }
                }
                if ($null -ne $c) { $w = $c.W; $h = $c.H; $date = $c.Date }
            } catch {}
            if (-not $date) { $date = Get-DateFromName $name }
            $ok = ($w -gt 0 -and $h -gt 0)
            $ratio = if ($ok) { [Math]::Max($w, $h) / [Math]::Min($w, $h) } else { -1.0 }
            $gk = "$ext|$($ratio.ToString('R', $inv))|$($h -gt $w)|$date"
            if ($groups.ContainsKey($gk)) { $groups[$gk].Count++ } else { $groups[$gk] = [PSCustomObject]@{ Ext=$ext; Ratio=$ratio; W=$w; H=$h; Date=$date; Count=1; Name=$name } }
            $sync.Done++
        }
        $sync.Groups = @($groups.Values)
        $sync.Cache = $cache
    }).AddArgument($src).AddArgument($incSub).AddArgument($skipFilter).AddArgument($SupportedExtensions).AddArgument($BackupDirPrefix).AddArgument($script:ScanSync).AddArgument($script:RatioCache.Clone()).AddArgument($StandardExtensions).AddArgument($fnTexts)

    $script:ScanAsyncResult = $script:ScanPowerShell.BeginInvoke()
    Update-ActionButton
    Update-RuleCounts
    $scanAnimTimer.Start()
}

# ==============================================================================
# Counts per rule (from the scan; recalculated instantly when rules or file types change)
# ==============================================================================
function Update-RuleCounts {
    $groups = $script:ScanGroups
    $isRen = $rdoRenameOnly.Checked
    $nRules = $script:Rules.Count
    $perRule = New-Object int[] ([Math]::Max(1, $nRules))
    $script:PlanCount = $null
    $unread = 0; $gap = 0; $ok = 0
    $script:DisabledHits = @{}   # rule that is off -> number of left out photos it would take
    $paths = @{}; $example = $null
    $noSub = ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked)
    $useRules = ((-not $isRen) -and (Test-SortUses "ratio"))

    if ($null -ne $groups) {
        $allIdx = -1
        for ($i = 0; $i -lt $nRules; $i++) { if ($script:Rules[$i].Active -and (Test-IsAllRatiosRule $script:Rules[$i])) { $allIdx = $i; break } }
        # Same conditions as in sorting: what has to be known about each photo
        $needDims = $isRen -or $chkPrefixRatio.Checked -or ($useRules -and $allIdx -lt 0) -or ((-not $noSub) -and (Test-SortUses "orientation"))
        $needDate = ((-not $isRen) -and (-not $noSub) -and (Test-SortUses "date"))
        $hitCache = @{}; $offCache = @{}
        # Copies of the rules that are off, switched on: tested exactly like the active ones
        $offRules = @(for ($i = 0; $i -lt $nRules; $i++) {
            $r = $script:Rules[$i]
            if (-not $r.Active -and -not (Test-IsAllRatiosRule $r)) { $c = $r.PSObject.Copy(); $c.Active = $true; [PSCustomObject]@{ Index=$i; Rule=$c } }
        })
        foreach ($g in $groups) {
            if ($script:UncheckedExtensions.Contains($g.Ext)) { continue }
            if ($g.Ratio -le 0 -and ($needDims -or ($needDate -and -not $g.Date))) { $unread += $g.Count; continue }
            $folder = ""
            if ($useRules) {
                $hit = $allIdx
                if ($hit -lt 0) {
                    if ($hitCache.ContainsKey($g.Ratio)) { $hit = $hitCache[$g.Ratio] }
                    else {
                        for ($i = 0; $i -lt $nRules; $i++) { if (Test-RuleMatch $script:Rules[$i] $g.Ratio) { $hit = $i; break } }
                        $hitCache[$g.Ratio] = $hit
                    }
                }
                if ($hit -lt 0) {
                    $gap += $g.Count
                    if (-not $offCache.ContainsKey($g.Ratio)) {
                        $off = -1
                        foreach ($o in $offRules) { if (Test-RuleMatch $o.Rule $g.Ratio) { $off = $o.Index; break } }
                        $offCache[$g.Ratio] = $off
                    }
                    $off = $offCache[$g.Ratio]
                    if ($off -ge 0) { $script:DisabledHits[$off] = [int]$script:DisabledHits[$off] + $g.Count }
                    continue
                }
                $perRule[$hit] += $g.Count
                $folder = $script:Rules[$hit].TargetFolder
            }
            $ok += $g.Count
            $path = if ($isRen -or $noSub) { "" } else { Get-LevelPath $folder (Get-OrientationKey $g.W $g.H) $g.Date $g.Ext }
            if ($paths.ContainsKey($path)) { $paths[$path] += $g.Count } else { $paths[$path] = $g.Count }
            if ($null -eq $example) { $example = [PSCustomObject]@{ Name=$g.Name; Ratio=$g.Ratio; Path=$path } }
        }
        $script:PlanCount = $ok
    }
    $script:GapCount = $gap
    $wasRules = $script:RulesViewShown
    Set-ResultView
    if ($wasRules -ne $script:RulesViewShown) { Update-AnomalyBanner }
    Update-FolderPreview $paths $example

    # Count column
    $scanning = ($null -ne $script:ScanPowerShell)
    $activeAll = @($script:Rules | Where-Object { $_.Active -and (Test-IsAllRatiosRule $_) }).Count -gt 0
    foreach ($row in $script:RuleRows) {
        $idx = $script:Rules.IndexOf($row.Rule)
        if (-not $row.Rule.Active) {
            $row.LblCount.Text = if ($activeAll) { Get-LocText "RuleStatusBlocked" } else { Get-LocText "RuleStatusDisabled" }
            $row.LblCount.ForeColor = $script:Theme.TextSecondary; $row.LblCount.Font = $script:FontRowItal
            $toolTip.SetToolTip($row.LblCount, $(if ($activeAll) { Get-LocText "TipRuleBlocked" } else { "" }))
            # This rule would take photos that are left out now
            if (-not $activeAll -and $script:DisabledHits.ContainsKey($idx)) {
                $row.LblCount.Text = Get-LocText "RuleStatusDisabledHits" $script:DisabledHits[$idx]
                $row.LblCount.ForeColor = $script:Theme.WarnBarText
                $toolTip.SetToolTip($row.LblCount, (Get-LocText "TipRuleDisabledHits" (Format-PhotoCount $script:DisabledHits[$idx])))
            }
        } elseif ($null -eq $groups) {
            $row.LblCount.Text = if ($scanning) { "…" } else { "–" }
            $row.LblCount.ForeColor = $script:Theme.TextSecondary; $row.LblCount.Font = $script:FontRow
            $toolTip.SetToolTip($row.LblCount, "")
        } else {
            $n = if ($idx -ge 0) { $perRule[$idx] } else { 0 }
            $row.LblCount.Text = (Format-PhotoCount $n)
            $row.LblCount.ForeColor = if ($n -gt 0) { $script:Theme.TextPrimary } else { $script:Theme.TextSecondary }
            $row.LblCount.Font = if ($n -gt 0) { $script:FontRowBold } else { $script:FontRow }
            $toolTip.SetToolTip($row.LblCount, "")
        }
    }

    # What will not be sorted
    if ($null -eq $groups) {
        $lblCounts.Links.Clear(); $lblCounts.Text = ""
    } else {
        $txt = ""; $links = @()
        if ($gap -gt 0) {
            $txt = (Get-LocText "CountsOutOfRules" (Format-PhotoCount $gap)) + "  "
            # From the folders to the rules; in the rules straight to the fix
            $act = if (-not $script:RulesViewShown) { @("Rules", "LinkEditRules") } elseif ($script:DisabledHits.Count -gt 0) { @("Enable", "LinkEnableRules") } else { @("Add", "BtnAddRule") }
            $cap = Get-LocText $act[1]
            $links += , @($txt.Length, $cap.Length, $act[0]); $txt += $cap
        }
        if ($unread -gt 0) {
            if ($txt) { $txt += "     " }
            $txt += (Get-LocText "CountsUnreadable" (Format-PhotoCount $unread)) + "  "
            $cap = Get-LocText "LinkCheckCodecs"
            $links += , @($txt.Length, $cap.Length, "Codecs"); $txt += $cap
        }
        $lblCounts.Links.Clear(); $lblCounts.Text = $txt; $lblCounts.Links.Clear()
        foreach ($l in $links) { [void]$lblCounts.Links.Add($l[0], $l[1], $l[2]) }
        $toolTip.SetToolTip($lblCounts, $(if ($unread -gt 0) { Get-LocText "TipUnreadable" } else { "" }))
    }

    $lblCounts.Visible = ($lblCounts.Text -ne "")
    Update-TypesInfo
    Update-ResultTitle

    # Merged folders legend (with the number of photos going into each merged folder)
    $flpMerged.SuspendLayout()
    while ($flpMerged.Controls.Count -gt 0) { $c = $flpMerged.Controls[0]; $flpMerged.Controls.RemoveAt(0); $c.Dispose() }
    if ($script:RulesViewShown -and @($script:MergedGroups).Count -gt 0) {
        $flpMerged.Controls.Add((New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "MergedLegend"); AutoSize=$true; Margin="0,3,6,0"; ForeColor=$script:Theme.TextSecondary; Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold) }))
        foreach ($mg in $script:MergedGroups) {
            $sum = 0
            foreach ($r in $mg.Rules) { $ri = $script:Rules.IndexOf($r); if ($ri -ge 0) { $sum += $perRule[$ri] } }
            $txt = "■ $($mg.Folder)  ←  " + (($mg.Rules | ForEach-Object { $_.Name }) -join " + ")
            if ($null -ne $groups) { $txt += "  ($(Format-PhotoCount $sum))" }
            $ml = New-Object System.Windows.Forms.Label -Property @{ Text=$txt; AutoSize=$true; Margin="0,3,18,0"; ForeColor=$mg.Color; UseMnemonic=$false; Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold) }
            $toolTip.SetToolTip($ml, (Get-LocText "TipMergedFolder" $mg.Folder))
            $flpMerged.Controls.Add($ml)
        }
        $flpMerged.Visible = $true
    } else { $flpMerged.Visible = $false }
    $flpMerged.ResumeLayout()

    Update-ActionButton
}

# "446 photos, without .gif  Choose types" under the working folder
function Update-TypesInfo {
    $link = ""
    if ($null -ne $script:ScanPowerShell -and -not $script:ScanTypesShown) { $txt = Get-LocText "TypesScanning" }
    elseif (@($script:TypeCheckBoxes).Count -eq 0) {
        $src = Get-CurrentSourcePath
        $txt = if ([string]::IsNullOrWhiteSpace($src)) { Get-LocText "TypesPickFolder" } elseif (-not [System.IO.Directory]::Exists($src)) { Get-LocText "TypesNoFolder" } else { Get-LocText "TypesNone" }
    } else {
        $n = 0; $off = @()
        foreach ($cb in $script:TypeCheckBoxes) {
            if ($cb.Checked) { $n += [int]([regex]::Match($cb.Text, '\((\d+)\)$').Groups[1].Value) } else { $off += [string]$cb.Tag }
        }
        $txt = Format-PhotoCount $n
        if ($off.Count -gt 2) { $txt = Get-LocText "TypesSomeOff" $txt $off.Count } elseif ($off.Count -gt 0) { $txt = Get-LocText "TypesWithout" $txt ($off -join ", ") }
        $link = Get-LocText "TypesChoose"
    }
    $lnkTypes.Text = if ($link) { "$txt   $link" } else { $txt }
    $lnkTypes.LinkArea = if ($link) { New-Object System.Windows.Forms.LinkArea(($txt.Length + 3), $link.Length) } else { New-Object System.Windows.Forms.LinkArea(0, 0) }
}

# Headline of the result
function Update-ResultTitle {
    $ren = $rdoRenameOnly.Checked
    $lblTitle2.Text = if ($null -ne $script:ScanPowerShell) { Get-LocText "TitleScanning" }
        elseif ($null -eq $script:PlanCount) { Get-LocText "TitleNoFolder" }
        elseif ($script:PlanCount -eq 0 -and $script:GapCount -gt 0) { Get-LocText $(if (@($script:Rules | Where-Object { $_.Active }).Count -eq 0) { "TitleNoRatioOn" } else { "TitleNoRatioFits" }) }
        elseif ($script:PlanCount -eq 0) { Get-LocText "BtnNothingToSort" }
        elseif ($ren) { Get-LocText "TitleRename" }
        elseif ($rdoDestEachSub.Checked) { Get-LocText "TitleEachSub" }
        else { Get-LocText "TitleFolders" (Format-FolderCount $script:PreviewCount) }
}

# Main button says what will happen: "Move 249 photos" (disabled when there is nothing to do)
function Update-ActionButton {
    if ($script:IsRunning) { return }
    $isRen = $rdoRenameOnly.Checked
    $src = Get-CurrentSourcePath
    $tip = ""
    if ($null -ne $script:ScanPowerShell) {
        $btnAction.Text = (Get-LocText "BtnScanning"); $btnAction.Enabled = $false
    } elseif ([string]::IsNullOrWhiteSpace($src) -or (-not (Test-Path -LiteralPath $src -PathType Container))) {
        $btnAction.Text = (Get-LocText "BtnPickFolder"); $btnAction.Enabled = $false
    } elseif ($null -eq $script:PlanCount) {
        $btnAction.Text = if ($isRen) { Get-LocText "BtnStartRename" } else { Get-LocText "BtnStartSort" }; $btnAction.Enabled = $true
    } elseif ($script:PlanCount -eq 0) {
        $btnAction.Text = (Get-LocText "BtnNothingToSort"); $btnAction.Enabled = $false
        $tip = (Get-LocText "TipNothingToSort")
    } else {
        $key = if ($isRen) { "BtnDoRename" } elseif ($rdoMove.Checked) { "BtnDoMove" } else { "BtnDoCopy" }
        $btnAction.Text = (Get-LocText $key (Format-PhotoCount $script:PlanCount -Object)); $btnAction.Enabled = $true
    }
    $toolTip.SetToolTip($btnAction, $tip)
}

function Update-AnomalyBanner {
    $limTxt = Format-Ratio $script:MaxCheckedRatio
    $allRule = $script:Rules | Where-Object { $_.Active -and (Test-IsAllRatiosRule $_) } | Select-Object -First 1
    $one = Format-Ratio 1.0

    $activeFilterText = ""
    if ($null -ne $allRule) {
        $activeFilterText = (Get-LocText "FilterAllActive")
    } else {
        $activeRatioRules = @($script:Rules | Where-Object { $_.Active -and (-not (Test-IsAllRatiosRule $_)) })
        if ($activeRatioRules.Count -eq 0) {
            $activeFilterText = ""   # said by the headline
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
            $topDisplay = Format-Ratio $script:MaxCheckedRatio
            for ($i = 0; $i -lt ($pts.Count - 1); $i++) {
                $pA = $pts[$i]; $pB = $pts[$i + 1]
                $mid = if ($pB -ge 999.0) { $pA + 1.0 } else { ($pA + $pB) / 2.0 }
                $covered = @($activeRatioRules | Where-Object { Test-RuleMatch $_ $mid -IgnoreActive }).Count -gt 0
                if ($covered) {
                    if ($null -eq $spanStart) { $spanStart = $pA }
                    if ($i -eq ($pts.Count - 2)) { $spans.Add("$wFrom $(Format-Ratio $spanStart) $wTo $topDisplay") }
                } elseif ($null -ne $spanStart) {
                    $spans.Add("$wFrom $(Format-Ratio $spanStart) $wTo $(Format-Ratio $pA)")
                    $spanStart = $null
                }
            }

            if ($spans.Count -eq 1 -and $spans[0] -eq "$wFrom $one $wTo $topDisplay") {
                $activeFilterText = (Get-LocText "FilterFullCoverage" $topDisplay)
            } elseif ($spans.Count -gt 0) {
                $activeFilterText = (Get-LocText "FilterSpansPrefix") + ($spans -join ",  ")
            } else {
                $activeFilterText = (Get-LocText "FilterExactOnly")
            }
        }
    }
    $toolTip.SetToolTip($lblFilterStatusBanner, $activeFilterText)
    $lblFilterStatusBanner.Text = $activeFilterText
    # Rules without gaps need no comment
    $lblFilterStatusBanner.Visible = ($script:RulesViewShown -and $activeFilterText -ne "" -and $activeFilterText -ne (Get-LocText "FilterFullCoverage" (Format-Ratio $script:MaxCheckedRatio)))

    $anom = Get-RangeAnomalies $script:Rules
    if ($anom.HasAnomalies -and $null -eq $allRule -and (-not $rdoRenameOnly.Checked) -and (Test-SortUses "ratio")) {
        $parts = @(); $detail = New-Object System.Text.StringBuilder
        [void]$detail.AppendLine((Get-LocText "AnomalyDetailHdr" $limTxt))
        if ($anom.Gaps.Count -gt 0) {
            $parts += (Get-LocText "AnomalyGapTag" (($anom.Gaps | ForEach-Object { $_.Text }) -join "; "))
            foreach ($g in $anom.Gaps) { [void]$detail.AppendLine("  • " + (Get-LocText "AnomalyGapTag" $g.Text)) }
        }
        if ($anom.Overlaps.Count -gt 0) {
            $parts += (Get-LocText "AnomalyOverlapTag" (($anom.Overlaps | ForEach-Object { $_.Text }) -join "; "))
            foreach ($o in $anom.Overlaps) { [void]$detail.AppendLine("  • " + (Get-LocText "AnomalyOverlapTag" $o.Text)) }
        }
        $script:LastAnomaliesText = $detail.ToString()
        $lblAnomalyBanner.Text = (Get-LocText "AnomalyBannerPrefix") + ($parts -join "   |   ")
        $toolTip.SetToolTip($lblAnomalyBanner, $script:LastAnomaliesText + "`r`n" + (Get-LocText "AnomalyBannerMore"))
        $lblAnomalyBanner.Visible = $true
    } else {
        $script:LastAnomaliesText = ""
        $lblAnomalyBanner.Visible = $false
    }
}

# ==============================================================================
# Explorer right-click entry
# ==============================================================================
function Test-ContextMenuInstalled { return ((Test-Path $RegDirKey) -or (Test-Path $RegBgKey)) }

# Right-click entries start the app through PhotoRatioSorter.exe (no console window). Without the launcher
# (e.g. source only, not built) PowerShell is started directly - works, but a console window flashes.
# Older versions used a .vbs launcher; Repair-ContextMenu rewrites such entries on the next start.
function Get-ContextMenuCommand([string]$Placeholder) {
    if (Test-Path -LiteralPath $LauncherPath) { return "`"$LauncherPath`" `"$Placeholder`"" }
    return "powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$ScriptPath`" -InitialFolder `"$Placeholder`""
}

# Icon of the entry: taken from the launcher EXE when present. Explorer caches menu icons by path, so a new
# path also makes it show a changed icon (the .ico path keeps showing an old cached picture).
function Get-ContextMenuIcon {
    if (Test-Path -LiteralPath $LauncherPath) { return "`"$LauncherPath`",0" }
    return $IconPath
}

function Install-ContextMenu {
    $ctxLbl = Get-LocText "ContextMenuLabel"
    New-Item -Path $RegDirKey -Value $ctxLbl -Force | Out-Null; New-Item -Path "$RegDirKey\command" -Value (Get-ContextMenuCommand "%1") -Force | Out-Null
    New-Item -Path $RegBgKey  -Value $ctxLbl -Force | Out-Null; New-Item -Path "$RegBgKey\command" -Value (Get-ContextMenuCommand "%V") -Force | Out-Null
    $ctxIcon = Get-ContextMenuIcon
    if ((Test-Path -LiteralPath $LauncherPath) -or (Test-Path -LiteralPath $IconPath)) { Set-ItemProperty -Path $RegDirKey -Name "Icon" -Value $ctxIcon; Set-ItemProperty -Path $RegBgKey -Name "Icon" -Value $ctxIcon }
}

# If the right-click entry exists but points to an old location/command (app moved, older version), fix it silently
function Repair-ContextMenu {
    if (-not (Test-ContextMenuInstalled)) { return }
    try {
        $curCmd  = (Get-Item -LiteralPath "$RegDirKey\command" -ErrorAction Stop).GetValue("")
        $curIcon = (Get-Item -LiteralPath $RegDirKey -ErrorAction Stop).GetValue("Icon")
        if ($curCmd -ne (Get-ContextMenuCommand "%1") -or $curIcon -ne (Get-ContextMenuIcon)) { Install-ContextMenu }
    } catch {
        try { Install-ContextMenu } catch { Write-ErrorLog "Context menu repair failed: $($_.Exception.Message)" }
    }
}

function Get-ContextMenuButtonText {
    if (Test-ContextMenuInstalled) { return (Get-LocText "BtnRemoveContext") } else { return (Get-LocText "BtnAddContext") }
}

# Adds or removes the right-click entry (button in Settings)
function Switch-ContextMenu($Owner) {
    try {
        if (Test-ContextMenuInstalled) {
            Remove-Item -Path $RegDirKey -Recurse -Force -ErrorAction SilentlyContinue; Remove-Item -Path $RegBgKey -Recurse -Force -ErrorAction SilentlyContinue
            [void](Show-AppMessage (Get-LocText "ContextRemovedMsg") (Get-LocText "DoneTitle") "OK" "Information" $Owner)
        } else {
            Install-ContextMenu
            [void](Show-AppMessage (Get-LocText "ContextAddedMsg") (Get-LocText "DoneTitle") "OK" "Information" $Owner)
        }
    } catch { [void](Show-AppMessage (Get-LocText "ContextErrorMsg" $_.Exception.Message) (Get-LocText "ErrorTitle") "OK" "Error" $Owner) }
}

function Reset-AllSettings {
    if ((Show-AppMessage (Get-LocText "ResetConfirmMsg") (Get-LocText "ResetConfirmTitle") "YesNo" "Question") -ne [System.Windows.Forms.DialogResult]::Yes) { return }
    $script:Rules.Clear(); $script:FolderPool.Clear(); $script:UncheckedExtensions.Clear()
    foreach ($dr in (Get-DefaultRules)) { [void]$script:Rules.Add($dr); [void]$script:FolderPool.Add($dr.TargetFolder) }
    $script:MaxCheckedRatio = 3.0; $script:RatioTolerance = 0.005; $script:UserPrefixRatioChecked = $true; $script:PrefixDecimalComma = $false; $chkPrefixRatio.Checked = $true
    Update-PrefixTooltip
    $script:SortBy = "ratio"; $script:SortThenBy = "none"; $script:SortThenBy3 = "none"; $script:SortThenBy4 = "none"; $script:DateFormat = "ym"; $script:ShowRulesView = $false; Update-SortCombos
    $rdoCopy.Checked=$true; $rdoDestWork.Checked=$true; $chkNoSubfolders.Checked=$false; $chkSubfolders.Checked=$false
    Update-TargetPathUI; Rebuild-RulesPanel; Invoke-ScanFolderTypes; Request-DelayedSaveConfig
}

# ==============================================================================
# Target mode UI
# ==============================================================================
function Update-TargetPathUI {
    $isRen = $rdoRenameOnly.Checked
    if ($isRen) {
        $script:IsFormattingPath = $true
        try {
            $txtTarget.Text = (Get-LocText "TargetRenameOnlyDisplay")
            $toolTip.SetToolTip($txtTarget, (Get-LocText "TargetRenameOnlyTip"))
        } finally { $script:IsFormattingPath = $false }

        $txtTarget.Enabled = $false
        $btnBrowseTarget.Enabled = $false
        $chkNoSubfolders.Enabled = $false
        $chkSubfolders.Enabled = (-not $script:IsRunning)
        
        $script:IsUpdatingUI = $true
        try {
            $chkPrefixRatio.Checked = $true
            $chkPrefixRatio.Enabled = $false
        } finally { $script:IsUpdatingUI = $false }
    } else {
        $script:IsUpdatingUI = $true
        try {
            $chkPrefixRatio.Checked = $script:UserPrefixRatioChecked
            $chkPrefixRatio.Enabled = (-not $script:IsRunning)
        } finally { $script:IsUpdatingUI = $false }

        if ($rdoDestWork.Checked) {
            Set-PathBoxDisplay (Get-CurrentSourcePath) $false $false
            $txtTarget.Enabled = $false
            $btnBrowseTarget.Enabled = $false
            $chkNoSubfolders.Checked = $false
            $chkNoSubfolders.Enabled = $false
            $chkSubfolders.Enabled = (-not $script:IsRunning)
        } elseif ($rdoDestEachSub.Checked) {
            Set-PathBoxDisplay (Get-LocText "TargetEachSubDisplay") $false $false
            $txtTarget.Enabled = $false
            $btnBrowseTarget.Enabled = $false
            $chkNoSubfolders.Checked = $false
            $chkNoSubfolders.Enabled = $false
            $chkSubfolders.Checked = $true
            $chkSubfolders.Enabled = $false
        } else {
            # Own target folder: the last one chosen; without one (or an old saved display text) the working folder
            $own = "$script:TargetPathFull".Trim()
            if (-not $own -or $own.StartsWith("(") -or -not [IO.Path]::IsPathRooted($own)) { $own = Get-CurrentSourcePath }
            Set-PathBoxDisplay $own $false
            $txtTarget.Enabled = (-not $script:IsRunning)
            $btnBrowseTarget.Enabled = (-not $script:IsRunning)
            $chkNoSubfolders.Enabled = (-not $script:IsRunning)
            $chkSubfolders.Enabled = (-not $script:IsRunning)
        }
    }
    $keep = $script:IsUpdatingUI; $script:IsUpdatingUI = $true
    try { $cmbDest.SelectedIndex = if ($rdoDestEachSub.Checked) { 1 } elseif ($rdoDestCustom.Checked) { 2 } else { 0 } } finally { $script:IsUpdatingUI = $keep }
    Set-OptionsLayout; Set-ResultView
    Update-ActionButton
}

# "Save to" drop-down. Another folder: asks for it right away, unless one was already chosen before
$cmbDest.Add_SelectedIndexChanged({
    if ($script:IsUpdatingUI -or $cmbDest.SelectedIndex -lt 0) { return }
    switch ($cmbDest.SelectedIndex) {
        0 { $rdoDestWork.Checked = $true }
        1 { $rdoDestEachSub.Checked = $true }
        2 {
            $own = "$script:TargetPathFull".Trim().TrimEnd('\')
            if ($own -and [IO.Path]::IsPathRooted($own) -and $own -ne (Get-CurrentSourcePath).TrimEnd('\')) { $rdoDestCustom.Checked = $true }
            else { Invoke-Later @{ Kind="PickTarget" } }
        }
    }
})
function Select-TargetFolder {
    $fbd = New-Object System.Windows.Forms.FolderBrowserDialog -Property @{ Description=(Get-LocText "BrowseTargetDesc") }
    $cur = "$script:TargetPathFull"; if (-not $cur.Trim() -or -not [System.IO.Directory]::Exists($cur)) { $cur = Get-CurrentSourcePath }
    if ($cur -and [System.IO.Directory]::Exists($cur)) { $fbd.SelectedPath = $cur }
    $ok = ($fbd.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK); $path = $fbd.SelectedPath; $fbd.Dispose()
    if ($ok) {
        Set-PathBoxDisplay $path $false
        if ($rdoDestCustom.Checked) { Update-TargetPathUI; Refresh-FolderUI; if ((Get-ScanKey) -ne $script:LastScannedKey) { Invoke-ScanFolderTypes }; Request-DelayedSaveConfig }
        else { $rdoDestCustom.Checked = $true }
    } else { Update-TargetPathUI }   # canceled: the drop-down goes back to the current choice
}

# ==============================================================================
# Folder levels: sort by / then by (up to 4 levels) / date format
# ==============================================================================
$script:SortKeys1 = @("ratio", "date", "orientation", "type")
$script:SortKeys2 = @()
$script:SortKeys3 = @()
$script:SortKeys4 = @()
$script:SortKeyText = @{ ratio="SortRatio"; date="SortDate"; orientation="SortOrientation"; type="SortType"; none="SortNone" }

function Update-SortCombos {
    $keep = $script:IsUpdatingUI; $script:IsUpdatingUI = $true
    try {
        if ($script:SortKeys1 -notcontains $script:SortBy) { $script:SortBy = "ratio" }
        if ($script:SortThenBy -eq $script:SortBy -or $script:SortKeys1 -notcontains $script:SortThenBy) { $script:SortThenBy = "none" }
        if ($script:SortThenBy -eq "none" -or $script:SortThenBy3 -in @($script:SortBy, $script:SortThenBy) -or $script:SortKeys1 -notcontains $script:SortThenBy3) { $script:SortThenBy3 = "none" }
        if ($script:SortThenBy3 -eq "none" -or $script:SortThenBy4 -in @($script:SortBy, $script:SortThenBy, $script:SortThenBy3) -or $script:SortKeys1 -notcontains $script:SortThenBy4) { $script:SortThenBy4 = "none" }
        if ($script:DateFormats -notcontains $script:DateFormat) { $script:DateFormat = "ym" }

        $cmbSortBy.Items.Clear()
        foreach ($k in $script:SortKeys1) { [void]$cmbSortBy.Items.Add((Get-LocText $script:SortKeyText[$k])) }
        $cmbSortBy.SelectedIndex = [array]::IndexOf($script:SortKeys1, $script:SortBy)

        $script:SortKeys2 = @("none") + @($script:SortKeys1 | Where-Object { $_ -ne $script:SortBy })
        $cmbThenBy.Items.Clear()
        foreach ($k in $script:SortKeys2) { [void]$cmbThenBy.Items.Add((Get-LocText $script:SortKeyText[$k])) }
        $cmbThenBy.SelectedIndex = [array]::IndexOf($script:SortKeys2, $script:SortThenBy)

        $script:SortKeys3 = @("none") + @($script:SortKeys2 | Where-Object { $_ -ne "none" -and $_ -ne $script:SortThenBy })
        $cmbThenBy3.Items.Clear()
        foreach ($k in $script:SortKeys3) { [void]$cmbThenBy3.Items.Add((Get-LocText $script:SortKeyText[$k])) }
        $cmbThenBy3.SelectedIndex = [array]::IndexOf($script:SortKeys3, $script:SortThenBy3)

        $script:SortKeys4 = @("none") + @($script:SortKeys3 | Where-Object { $_ -ne "none" -and $_ -ne $script:SortThenBy3 })
        $cmbThenBy4.Items.Clear()
        foreach ($k in $script:SortKeys4) { [void]$cmbThenBy4.Items.Add((Get-LocText $script:SortKeyText[$k])) }
        $cmbThenBy4.SelectedIndex = [array]::IndexOf($script:SortKeys4, $script:SortThenBy4)

        $cmbDateFmt.Items.Clear()
        $today = [DateTime]::Today.ToString("yyyy-MM-dd", $InvCulture)
        foreach ($k in $script:DateFormats) { [void]$cmbDateFmt.Items.Add((Get-LocText "DateFmt_$k") + " (" + (Format-DateFolder $today $k) + ")") }
        $cmbDateFmt.SelectedIndex = [array]::IndexOf($script:DateFormats, $script:DateFormat)
    } finally { $script:IsUpdatingUI = $keep }
}

# The files have to be found again only when subfolders are included (already sorted folders are skipped)
function Invoke-SortLevelsChanged {
    $script:ShowRulesView = $false
    Update-SortCombos; Set-OptionsLayout; Set-ResultView; Refresh-FolderUI
    if ($script:ConfigLoaded -and (Get-ScanKey) -ne $script:LastScannedKey) { Invoke-ScanFolderTypes }
    Request-DelayedSaveConfig
}
$cmbSortBy.Add_SelectedIndexChanged({
    if ($script:IsUpdatingUI -or $cmbSortBy.SelectedIndex -lt 0) { return }
    $old = $script:SortBy; $script:SortBy = $script:SortKeys1[$cmbSortBy.SelectedIndex]
    if ($script:SortThenBy -eq $script:SortBy) { $script:SortThenBy = $old }
    elseif ($script:SortThenBy3 -eq $script:SortBy) { $script:SortThenBy3 = $old }
    elseif ($script:SortThenBy4 -eq $script:SortBy) { $script:SortThenBy4 = $old }
    Invoke-SortLevelsChanged
})
$cmbThenBy.Add_SelectedIndexChanged({
    if ($script:IsUpdatingUI -or $cmbThenBy.SelectedIndex -lt 0) { return }
    $old = $script:SortThenBy; $script:SortThenBy = $script:SortKeys2[$cmbThenBy.SelectedIndex]
    if ($script:SortThenBy -ne "none") {
        if ($script:SortThenBy3 -eq $script:SortThenBy) { $script:SortThenBy3 = $old }
        elseif ($script:SortThenBy4 -eq $script:SortThenBy) { $script:SortThenBy4 = $old }
    }
    Invoke-SortLevelsChanged
})
$cmbThenBy3.Add_SelectedIndexChanged({
    if ($script:IsUpdatingUI -or $cmbThenBy3.SelectedIndex -lt 0) { return }
    $old = $script:SortThenBy3; $script:SortThenBy3 = $script:SortKeys3[$cmbThenBy3.SelectedIndex]
    if ($script:SortThenBy3 -ne "none" -and $script:SortThenBy4 -eq $script:SortThenBy3) { $script:SortThenBy4 = $old }
    Invoke-SortLevelsChanged
})
$cmbThenBy4.Add_SelectedIndexChanged({
    if ($script:IsUpdatingUI -or $cmbThenBy4.SelectedIndex -lt 0) { return }
    $script:SortThenBy4 = $script:SortKeys4[$cmbThenBy4.SelectedIndex]; Invoke-SortLevelsChanged
})
$cmbDateFmt.Add_SelectedIndexChanged({
    if ($script:IsUpdatingUI -or $cmbDateFmt.SelectedIndex -lt 0) { return }
    $script:DateFormat = $script:DateFormats[$cmbDateFmt.SelectedIndex]; Invoke-SortLevelsChanged
})

# Folder preview + example (from the scan): $Paths = folder -> number of photos
function Update-FolderPreview($Paths, $Example) {
    $isRen = $rdoRenameOnly.Checked
    $each = ($rdoDestEachSub.Checked -and -not $isRen)
    $script:PreviewCount = $Paths.Count; $script:PreviewMax = 1; $script:PreviewNameW = 60
    $lvFolders.Columns[0].Width = 100
    $lvFolders.BeginUpdate()
    try {
        $lvFolders.Items.Clear()
        $noDate = Get-LocText "FolderNoDate"
        # Photos without a date first, so that they are not overlooked at the end of a long list
        foreach ($k in ($Paths.Keys | Sort-Object @{ Expression={ if (@($_.Split('\')) -contains $noDate) { 0 } else { 1 } } }, @{ Expression={ $_ } })) {
            $label = if ($isRen) { Get-LocText "PlanCatCurrentFolder" } elseif (-not $k) { Get-LocText "LabelDirect" } elseif ($each) { Get-LocText "PlanCatEachSubSuffix" $k } else { $k }
            $it = New-Object System.Windows.Forms.ListViewItem($label)
            [void]$it.SubItems.Add((Format-PhotoCount $Paths[$k])); $it.Tag = [int]$Paths[$k]
            $script:PreviewMax = [Math]::Max($script:PreviewMax, $it.Tag)
            $script:PreviewNameW = [Math]::Max($script:PreviewNameW, [System.Windows.Forms.TextRenderer]::MeasureText($label, $lvFolders.Font).Width)
            if (-not $isRen -and $k -and @($k.Split('\')) -contains $noDate) { $it.ForeColor = $script:Theme.MergedText; $it.ToolTipText = (Get-LocText "TipNoDate") }
            [void]$lvFolders.Items.Add($it)
        }
    } finally { $lvFolders.EndUpdate() }
    Set-FolderColumns

    $txt = ""
    if ($null -ne $Example) {
        $nm = $Example.Name
        if (($isRen -or $chkPrefixRatio.Checked) -and $Example.Ratio -gt 0) { $sp = Split-RatioPrefix $nm; $nm = (Format-RatioPrefix $Example.Ratio) + $sp.RestName }
        $sub = if ($Example.Path) { "$($Example.Path)\$nm" } elseif ($isRen -or $each) { $nm } else { (Format-ShortPath (Get-CurrentTargetPath) 50).TrimEnd('\') + "\$nm" }
        $txt = Get-LocText $(if ($isRen) { "ExampleRename" } else { "ExampleGoes" }) $Example.Name $(if ($isRen) { $nm } else { $sub })
    }
    $lblExample.Text = $txt
    $toolTip.SetToolTip($lblExample, $(if ($null -eq $Example -or $isRen -or $each) { $txt } else { $(if ($Example.Path) { (Get-CurrentTargetPath).TrimEnd('\') + "\$sub" } else { $txt }) }))
}

# ==============================================================================
# Folder list actions (from the folder dropdown of a rule)
# ==============================================================================
function Test-FolderRenameAllowed {
    return (-not ($rdoRenameOnly.Checked -or ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked) -or $rdoDestEachSub.Checked))
}

function Find-PoolFolder([string]$Name) {
    foreach ($f in $script:FolderPool) { if ($f.Equals($Name, [System.StringComparison]::OrdinalIgnoreCase)) { return $f } }
    return $null
}

function Invoke-NewFolderForRule($Rule) {
    $nn = Show-RenameDialog $form "" (Get-LocText "NewFolderDlgTitle") (Get-LocText "NewFolderDlgPrompt") (Get-LocText "BtnCreateAndUse")
    if ([string]::IsNullOrWhiteSpace($nn)) { return }
    if (-not (Test-ValidFolderName $nn)) { [void](Show-AppMessage (Get-LocText "InvalidFolderMsg") (Get-LocText "InvalidFolderTitle") "OK" "Warning"); return }
    $existing = Find-PoolFolder $nn
    if ($null -eq $existing) { [void]$script:FolderPool.Add($nn); $existing = $nn }
    $Rule.TargetFolder = $existing
    Refresh-FolderUI; Request-DelayedSaveConfig
}

# Renames a planned folder for all rules that use it. A folder that already exists on disk is not
# renamed (the photos already in it would stay under the old name).
function Invoke-RenameFolder([string]$Old) {
    if (-not (Test-FolderRenameAllowed)) { return }
    $tRoot = Get-CurrentTargetPath
    if (-not [string]::IsNullOrWhiteSpace($tRoot) -and [System.IO.Directory]::Exists((Join-Path $tRoot $Old))) {
        [void](Show-AppMessage (Get-LocText "CannotRenameExistingFolder" $Old) (Get-LocText "ForbiddenTitle") "OK" "Warning"); return
    }
    $new = Show-RenameDialog $form $Old
    if ($null -eq $new -or $new -eq $Old) { return }
    if (-not (Test-ValidFolderName $new)) { [void](Show-AppMessage (Get-LocText "InvalidFolderMsg") (Get-LocText "ErrorTitle") "OK" "Error"); return }
    $poolIdx = $script:FolderPool.IndexOf($Old)
    for ($i = 0; $i -lt $script:FolderPool.Count; $i++) {
        if ($i -ne $poolIdx -and $script:FolderPool[$i].Equals($new, [System.StringComparison]::OrdinalIgnoreCase)) { [void](Show-AppMessage (Get-LocText "FolderAlreadyExists" $new) (Get-LocText "WarningTitle") "OK" "Warning"); return }
    }
    if ($poolIdx -ge 0) { $script:FolderPool[$poolIdx] = $new }
    foreach ($r in $script:Rules) { if ($r.TargetFolder -eq $Old) { $r.TargetFolder = $new } }
    Refresh-FolderUI; Request-DelayedSaveConfig
}

function Get-UnusedPoolFolders {
    return @($script:FolderPool | Where-Object { $fn = $_; @($script:Rules | Where-Object { $_.TargetFolder -eq $fn }).Count -eq 0 })
}
function Remove-UnusedPoolFolders {
    foreach ($fn in (Get-UnusedPoolFolders)) { if ($script:FolderPool.Count -gt 1) { [void]$script:FolderPool.Remove($fn) } }
    Refresh-FolderUI; Request-DelayedSaveConfig
}

# Owner-drawn folder dropdown: merged folders in their color, actions (new / rename / clean) at the end
$script:FolderComboDraw = {
    param($s, $e)
    if ($e.Index -lt 0 -or $e.Index -ge $s.Items.Count) { return }
    $it = $s.Items[$e.Index]
    $isEdit = (($e.State -band [System.Windows.Forms.DrawItemState]::ComboBoxEdit) -ne 0)
    $isSel  = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -ne 0) -and (-not $isEdit)
    $bgCol = if ($isSel) { if ($script:Theme.IsDark) { [System.Drawing.Color]::FromArgb(60,60,60) } else { [System.Drawing.Color]::FromArgb(220,235,252) } } else { $s.BackColor }
    $bg = New-Object System.Drawing.SolidBrush($bgCol); $e.Graphics.FillRectangle($bg, $e.Bounds); $bg.Dispose()
    $font = $script:FontRow; $col = $script:Theme.TextPrimary
    if ($it -is [string]) {
        $txt = $it
        if ($script:MergedColors.ContainsKey($it)) { $col = $script:MergedColors[$it]; $font = $script:FontRowBold }
        if (-not $s.Enabled) { $col = $script:Theme.TextSecondary }
    } else {
        $txt = $it.Text; $col = $script:Theme.Accent; $font = $script:FontRowItal
        if ($it.First -and -not $isEdit) {
            $pen = New-Object System.Drawing.Pen($script:Theme.CardBorder, 1)
            $e.Graphics.DrawLine($pen, $e.Bounds.Left, $e.Bounds.Top, $e.Bounds.Right, $e.Bounds.Top); $pen.Dispose()
        }
    }
    $tb = New-Object System.Drawing.SolidBrush($col)
    $e.Graphics.DrawString($txt, $font, $tb, ($e.Bounds.X + 3), ($e.Bounds.Y + 2))
    $tb.Dispose()
}

function Set-FolderComboItems($Row, [bool]$NoSubMode) {
    $cmb = $Row.CmbFolder; $rule = $Row.Rule
    $cmb.Items.Clear()
    foreach ($fn in $script:FolderPool) { [void]$cmb.Items.Add($fn) }
    $first = $true
    [void]$cmb.Items.Add([PSCustomObject]@{ Action="NewFolder"; Text=(Get-LocText "CmbNewFolder"); First=$first }); $first = $false
    if (Test-FolderRenameAllowed) { [void]$cmb.Items.Add([PSCustomObject]@{ Action="RenameFolder"; Text=(Get-LocText "CmbRenameFolder" $rule.TargetFolder); First=$false }) }
    $unused = @(Get-UnusedPoolFolders).Count
    if ($unused -gt 0) { [void]$cmb.Items.Add([PSCustomObject]@{ Action="CleanFolders"; Text=(Get-LocText "CmbCleanFolders" $unused); First=$false }) }
    $idx = $script:FolderPool.IndexOf($rule.TargetFolder)
    if ($idx -lt 0 -and $script:FolderPool.Count -gt 0) { $idx = 0; $rule.TargetFolder = $script:FolderPool[0] }
    if ($idx -ge 0) { $cmb.SelectedIndex = $idx }
}

# ==============================================================================
# Rules table
# ==============================================================================
function Refresh-FolderUI {
    if ($script:IsUpdatingUI) { return }
    $script:IsUpdatingUI = $true
    try {
        $activeAllRule = $script:Rules | Where-Object { $_.Active -and (Test-IsAllRatiosRule $_) } | Select-Object -First 1
        $noSubMode = ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked)

        # Folders that get photos from 2+ active rules = merged; each such folder gets its own color
        $script:MergedColors = @{}; $groups = @()
        if (-not $noSubMode -and $null -eq $activeAllRule) {
            # (a plain hashtable + key list: @() over an [ordered] item fails in PowerShell 5.1)
            $byFolder = @{}; $folderOrder = New-Object System.Collections.Generic.List[string]
            foreach ($r in $script:Rules) {
                if (-not $r.Active -or [string]::IsNullOrWhiteSpace($r.TargetFolder)) { continue }
                if (-not $byFolder.ContainsKey($r.TargetFolder)) { $byFolder[$r.TargetFolder] = New-Object System.Collections.Generic.List[object]; $folderOrder.Add($r.TargetFolder) }
                $byFolder[$r.TargetFolder].Add($r)
            }
            $gi = 0
            foreach ($fn in $folderOrder) {
                if ($byFolder[$fn].Count -lt 2) { continue }
                $col = $script:MergedPalette[$gi % $script:MergedPalette.Count]; $gi++
                $script:MergedColors[$fn] = $col
                $groups += [PSCustomObject]@{ Folder=$fn; Rules=$byFolder[$fn].ToArray(); Color=$col }
            }
        }
        $script:MergedGroups = $groups

        foreach ($rowUI in $script:RuleRows) {
            $rule = $rowUI.Rule; $arrow = $rowUI.FldFolder.Tag.Arrow
            if ($null -ne $activeAllRule -and $rule -ne $activeAllRule) {
                $rule.Active = $false; $rowUI.ChkActive.Checked = $false; $rowUI.ChkActive.Enabled = $false
            } else {
                $rowUI.ChkActive.Enabled = $true; $rowUI.ChkActive.Checked = $rule.Active
            }
            Set-FolderComboItems $rowUI $noSubMode
            $rowUI.CmbFolder.Enabled = ($rule.Active -and (-not $noSubMode)); $arrow.Visible = $rowUI.CmbFolder.Enabled
            $toolTip.SetToolTip($rowUI.CmbFolder, $(if ($noSubMode -and $rule.Active) { Get-LocText "TipDirectNoSub" } else { "" }))

            $mc = if ($rule.Active -and $script:MergedColors.ContainsKey($rule.TargetFolder)) { $script:MergedColors[$rule.TargetFolder] } else { $null }
            $rowUI.Strip.BackColor = if ($null -ne $mc) { $mc } else { $pnlRules.BackColor }
            $toolTip.SetToolTip($rowUI.Strip, $(if ($null -ne $mc) { Get-LocText "TipMergedFolder" $rule.TargetFolder } else { "" }))
            $rowUI.LblName.ForeColor = if (-not $rule.Active) { $script:Theme.TextSecondary } else { $script:Theme.TextPrimary }
        }
        Update-AnomalyBanner
    } finally { $script:IsUpdatingUI = $false }
    Update-RuleCounts
}

# Column positions depend on the table width (the window can be resized)
function Set-RuleRowsLayout {
    # Room for the vertical scrollbar is always kept, so a scrollbar never pushes the rows sideways
    $W = $pnlRules.Width - 2 - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth
    $cmbW = 172; $cntW = 90; $rowH = 40
    $nameW = [Math]::Max(120, $W - (32 + 8 + $cmbW + 8 + $cntW + 8 + 30 + 30 + 30))
    $xName = 32; $xCmb = $xName + $nameW + 8; $xCnt = $xCmb + $cmbW + 8; $xEd = $xCnt + $cntW + 8; $xDl = $xEd + 30; $xRs = $xDl + 30
    $sy = $pnlRules.AutoScrollPosition.Y
    $pnlRules.SuspendLayout()
    for ($i = 0; $i -lt $script:RuleRows.Count; $i++) {
        $r = $script:RuleRows[$i]; $y = 4 + ($i * $rowH) + $sy
        $r.Strip.SetBounds(0, $y + 1, 4, 30)
        $r.ChkActive.SetBounds(10, $y + 5, 20, 22)
        $r.LblName.SetBounds($xName, $y + 7, $nameW, 20)
        $r.FldFolder.SetBounds($xCmb, $y + 1, $cmbW, 30)
        $r.LblCount.SetBounds($xCnt, $y + 5, $cntW, 22)
        $r.BtnEdit.SetBounds($xEd, $y + 2, 28, 28)
        $r.BtnDel.SetBounds($xDl, $y + 2, 28, 28)
        $r.BtnReset.SetBounds($xRs, $y + 2, 28, 28)
    }
    $btnY = 8 + $script:RuleRows.Count * $rowH + $sy
    $btnAddRule.Location = New-Object System.Drawing.Point(27, $btnY)
    $btnResetRules.Location = New-Object System.Drawing.Point(($btnAddRule.Left + $btnAddRule.Width + 10), $btnY)
    $pnlRules.ResumeLayout()
    $h = $script:RuleHeaders
    $h["ColRule"].SetBounds($xName, 0, $nameW, 18)
    $h["ColTargetSub"].SetBounds($xCmb + 5, 0, $cmbW, 18)
    $h["ColCount"].SetBounds($xCnt, 0, $cntW, 18)
}
$pnlRules.Add_Resize({ Set-RuleRowsLayout })

function Rebuild-RulesPanel {
    Sort-RulesList $script:Rules
    $pnlRules.SuspendLayout()
    try {
        $pnlRules.Controls.Remove($btnAddRule)
        $pnlRules.Controls.Remove($btnResetRules)
        while ($pnlRules.Controls.Count -gt 0) { $c=$pnlRules.Controls[0]; $pnlRules.Controls.RemoveAt(0); $c.Dispose() }
        $script:RuleRows = @()
        $editIcon = [string][char]0xE70F; $delIcon = [string][char]0xE74D; $rstIcon = [string][char]0xE777

        for ($i = 0; $i -lt $script:Rules.Count; $i++) {
            $rule = $script:Rules[$i]
            $strip = New-Object System.Windows.Forms.Label -Property @{ BackColor=$pnlRules.BackColor }
            $chk = New-Object System.Windows.Forms.CheckBox -Property @{ Checked=$rule.Active; Tag=$rule; ForeColor=$script:Theme.TextPrimary }
            $chk.Add_CheckedChanged({
                if ($script:IsUpdatingUI) { return }
                $rTarget = $this.Tag
                if ($this.Checked -and (Test-IsAllRatiosRule $rTarget)) {
                    $othersAct = @($script:Rules | Where-Object { $_ -ne $rTarget -and $_.Active })
                    if ($othersAct.Count -gt 0) {
                        if ((Show-AppMessage (Get-LocText "ConfirmEnableAllMsg") (Get-LocText "ConfirmEnableAllTitle") "YesNo" "Question") -ne "Yes") {
                            $script:IsUpdatingUI = $true; $this.Checked = $false; $script:IsUpdatingUI = $false; return
                        }
                    }
                }
                $rTarget.Active = $this.Checked
                Refresh-FolderUI
                Request-DelayedSaveConfig
            })

            # "Up to 16:10 (≥ 1,06 and ≤ 16:10)"; the "All ratios" rule needs no repeated range
            $cond = Format-RuleCondition $rule
            $disp = "$(if($rule.IsCustom){'* '}else{''})$($rule.Name)  ($cond)"
            $lbl = New-Object System.Windows.Forms.Label -Property @{ Text=$disp; AutoEllipsis=$true; UseMnemonic=$false; ForeColor=$script:Theme.TextPrimary }
            if ($rule.IsCustom) { $lbl.Font = $script:FontRowBold }
            $toolTip.SetToolTip($lbl, $disp)

            $cmb = New-Object System.Windows.Forms.ComboBox -Property @{
                FlatStyle="Flat"; DropDownStyle="DropDownList"; DrawMode="OwnerDrawFixed"; ItemHeight=20; DropDownWidth=300; MaxDropDownItems=14; Tag=$rule
            }
            $fld = New-Field $cmb 190
            $cmb.Add_DrawItem($script:FolderComboDraw)
            $cmb.Add_SelectedIndexChanged({
                if ($script:IsUpdatingUI -or $null -eq $this.SelectedItem) { return }
                $sel = $this.SelectedItem; $rTarget = $this.Tag
                if ($sel -is [string]) {
                    $rTarget.TargetFolder = $sel; Refresh-FolderUI; Request-DelayedSaveConfig
                } else {
                    # An action item: put the folder back and run the action after the dropdown has closed
                    $script:IsUpdatingUI = $true
                    try { $this.SelectedIndex = $script:FolderPool.IndexOf($rTarget.TargetFolder) } finally { $script:IsUpdatingUI = $false }
                    Invoke-Later @{ Kind=$sel.Action; Rule=$rTarget; Folder=$rTarget.TargetFolder }
                }
            })

            $cnt = New-Object System.Windows.Forms.Label -Property @{ Text=""; TextAlign="MiddleRight"; ForeColor=$script:Theme.TextSecondary }

            $bEd = New-QuietButton $editIcon "0,0" "28,28" $script:Theme.CardBg -Icon; $bEd.Tag = $rule
            $toolTip.SetToolTip($bEd, (Get-LocText "TipEditRule"))
            $bEd.Add_Click({
                $tr = $this.Tag; $out = Show-RuleDialog $form $tr
                if ($null -ne $out) {
                    if ($out.Mode -eq "ReplaceAll") { $script:Rules.Clear(); foreach ($nr in $out.Rules) { [void]$script:Rules.Add($nr) } }
                    else { $ed=$out.Rule; $tr.Name=$ed.Name; $tr.Op1=$ed.Op1; $tr.Val1=$ed.Val1; $tr.Expr1=$ed.Expr1; $tr.Op2=$ed.Op2; $tr.Val2=$ed.Val2; $tr.Expr2=$ed.Expr2; $tr.Active=$ed.Active; $tr.TargetFolder=$ed.TargetFolder }
                    Rebuild-RulesPanel; Request-DelayedSaveConfig
                }
            })

            $bDl = New-QuietButton $delIcon "0,0" "28,28" $script:Theme.CardBg -Icon; $bDl.Tag = $rule; $bDl.Enabled = ($script:Rules.Count -gt 1)
            $toolTip.SetToolTip($bDl, (Get-LocText "TipDeleteRule"))
            $bDl.Add_Click({
                if ($script:Rules.Count -le 1) { return }
                $tr = $this.Tag; $res = Show-DeleteRuleDialog $form $tr
                if ($res.Action -eq "Cancel") { return }
                if ($res.Action -eq "ExtendLeft" -and $null -ne $res.LeftOrig) { $res.LeftOrig.Op2=$res.LeftNew.Op2; $res.LeftOrig.Val2=$res.LeftNew.Val2; $res.LeftOrig.Expr2=$res.LeftNew.Expr2 }
                elseif ($res.Action -eq "ExtendRight" -and $null -ne $res.RightOrig) { $res.RightOrig.Op1=$res.RightNew.Op1; $res.RightOrig.Val1=$res.RightNew.Val1; $res.RightOrig.Expr1=$res.RightNew.Expr1 }
                [void]$script:Rules.Remove($tr); Rebuild-RulesPanel; Request-DelayedSaveConfig
            })

            $isBuiltin = (-not $rule.IsCustom -and $DefaultRuleKeys.ContainsKey([string]$rule.Id))
            $bRs = New-QuietButton $rstIcon "0,0" "28,28" $script:Theme.CardBg -Icon; $bRs.Tag = $rule; $bRs.Visible = $isBuiltin
            $toolTip.SetToolTip($bRs, (Get-LocText "TipResetRuleFolder"))
            $bRs.Add_Click({
                $tr = $this.Tag
                $def = Get-DefaultRules | Where-Object { $_.Id -eq $tr.Id } | Select-Object -First 1
                if ($null -eq $def) { return }
                if ($tr.TargetFolder -eq $def.TargetFolder) { return }
                $tr.TargetFolder = $def.TargetFolder
                if ($script:FolderPool.IndexOf($def.TargetFolder) -lt 0) { [void]$script:FolderPool.Add($def.TargetFolder) }
                Refresh-FolderUI
                Request-DelayedSaveConfig
            })

            $pnlRules.Controls.AddRange(@($strip,$chk,$lbl,$fld,$cnt,$bEd,$bDl,$bRs))
            $script:RuleRows += [PSCustomObject]@{ Rule=$rule; Strip=$strip; ChkActive=$chk; LblName=$lbl; CmbFolder=$cmb; FldFolder=$fld; LblCount=$cnt; BtnEdit=$bEd; BtnDel=$bDl; BtnReset=$bRs }
        }
        $pnlRules.Controls.Add($btnAddRule)
        $pnlRules.Controls.Add($btnResetRules)
    } finally { $pnlRules.ResumeLayout() }
    Set-RuleRowsLayout
    Enable-FolderDrop $pnlRules
    Refresh-FolderUI
}

function Set-RunningUI([bool]$Running) {
    $script:IsRunning = $Running
    Save-AppState $Running
    $pnlLeft.Enabled = (-not $Running)
    $pnlBody.Enabled = (-not $Running)
    $progressBar.Visible = $Running

    if ($Running) {
        $btnUndo.Enabled = $false
        $btnAction.Enabled = $true
        $btnAction.Text = (Get-LocText "BtnStop")
        $btnAction.BackColor = $script:Theme.DangerBg
        $btnAction.ForeColor = $script:Theme.DangerText
    } else {
        $btnAction.ForeColor = $script:Theme.AccentText
        $btnAction.BackColor = if ($btnAction.Enabled) { $script:Theme.Accent } else { $script:Theme.ButtonBg }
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
    $wb = if ($form.WindowState -eq [System.Windows.Forms.FormWindowState]::Normal) { $form.Bounds } else { $form.RestoreBounds }
    $cfg = [ordered]@{
        ConfigVersion=2; Language=$script:LanguageSetting; FolderLanguage=$script:FolderLanguage; SourceFolder=(Get-CurrentSourcePath); TargetMode=$tMode; TargetFolder=$savedTarget
        SortBy=$script:SortBy; SortThenBy=$script:SortThenBy; SortThenBy3=$script:SortThenBy3; SortThenBy4=$script:SortThenBy4; DateFormat=$script:DateFormat
        NoSubfolders=$chkNoSubfolders.Checked; IncludeSubfolders=$chkSubfolders.Checked; OperationMode=$opMode
        PrefixRatioInName=[bool]$script:UserPrefixRatioChecked; PrefixDecimalComma=[bool]$script:PrefixDecimalComma; MaxCheckedRatio=$script:MaxCheckedRatio; RatioTolerance=$script:RatioTolerance
        UncheckedExtensions=@($script:UncheckedExtensions); FolderPool=@($script:FolderPool); RecentFolders=@($script:RecentFolders); Rules=$rulesData
        WindowWidth=$wb.Width; WindowHeight=$wb.Height; WindowMaximized=($form.WindowState -eq [System.Windows.Forms.FormWindowState]::Maximized)
    }
    try { Write-TextFileAtomic $ConfigPath ($cfg | ConvertTo-Json -Depth 5) }
    catch { Write-ErrorLog "Failed to save config.json: $($_.Exception.Message)" }
}

function Load-Config {
    if (Test-Path -LiteralPath $ConfigPath) {
        try {
            $cfg = (Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8) | ConvertFrom-Json
            if ($null -ne $cfg.SourceFolder) { Set-PathBoxDisplay ([string]$cfg.SourceFolder) $true }
            if ($null -ne $cfg.FolderLanguage) { $script:FolderLanguage = [string]$cfg.FolderLanguage }
            if ($null -ne $cfg.SortBy) { $script:SortBy = [string]$cfg.SortBy }
            if ($null -ne $cfg.SortThenBy) { $script:SortThenBy = [string]$cfg.SortThenBy }
            if ($null -ne $cfg.SortThenBy3) { $script:SortThenBy3 = [string]$cfg.SortThenBy3 }
            if ($null -ne $cfg.SortThenBy4) { $script:SortThenBy4 = [string]$cfg.SortThenBy4 }
            if ($null -ne $cfg.DateFormat) { $script:DateFormat = [string]$cfg.DateFormat }
            if ($null -ne $cfg.TargetMode) {
                if ($cfg.TargetMode -eq "EachSub") { $rdoDestEachSub.Checked = $true }
                elseif ($cfg.TargetMode -eq "Custom") { $rdoDestCustom.Checked = $true }
                else { $rdoDestWork.Checked = $true }
            } elseif ($null -ne $cfg.UseSourceAsTarget) {
                if ($cfg.UseSourceAsTarget) { $rdoDestWork.Checked = $true } else { $rdoDestCustom.Checked = $true }
            }
            if ($null -ne $cfg.TargetFolder) { Set-PathBoxDisplay ([string]$cfg.TargetFolder) $false }
            if ($null -ne $cfg.NoSubfolders) { $chkNoSubfolders.Checked = [bool]$cfg.NoSubfolders }
            # Another folder that is the working folder itself = simply the same folder
            if ($rdoDestCustom.Checked -and -not $chkNoSubfolders.Checked -and "$script:TargetPathFull".TrimEnd('\') -eq "$script:SourcePathFull".TrimEnd('\')) { $rdoDestWork.Checked = $true }
            if ($null -ne $cfg.IncludeSubfolders) { $chkSubfolders.Checked = [bool]$cfg.IncludeSubfolders }
            if ($null -ne $cfg.MaxCheckedRatio -and ([double]$cfg.MaxCheckedRatio -gt 1.0 -and [double]$cfg.MaxCheckedRatio -le 999.0)) { $script:MaxCheckedRatio = [double]$cfg.MaxCheckedRatio }
            if ($null -ne $cfg.RatioTolerance -and ([double]$cfg.RatioTolerance -ge 0.0 -and [double]$cfg.RatioTolerance -le 0.1)) { $script:RatioTolerance = [double]$cfg.RatioTolerance }
            if ($null -ne $cfg.UncheckedExtensions) {
                $script:UncheckedExtensions.Clear()
                foreach ($ue in $cfg.UncheckedExtensions) { if (-not [string]::IsNullOrWhiteSpace([string]$ue)) { [void]$script:UncheckedExtensions.Add(([string]$ue).ToLowerInvariant()) } }
            }
            if ($null -ne $cfg.RecentFolders) {
                $script:RecentFolders.Clear()
                foreach ($rf in @($cfg.RecentFolders)) { $s = [string]$rf; if (-not [string]::IsNullOrWhiteSpace($s) -and $script:RecentFolders.Count -lt 10) { $script:RecentFolders.Add($s) } }
            }
            if ($null -ne $cfg.PrefixDecimalComma) { $script:PrefixDecimalComma = [bool]$cfg.PrefixDecimalComma }
            if ($null -ne $cfg.PrefixRatioInName) {
                $script:UserPrefixRatioChecked = [bool]$cfg.PrefixRatioInName
                $chkPrefixRatio.Checked = $script:UserPrefixRatioChecked
            }
            if ($cfg.OperationMode -eq "Rename") { $rdoRenameOnly.Checked = $true }
            elseif ($cfg.OperationMode -eq "Move") { $rdoMove.Checked = $true }
            else { $rdoCopy.Checked = $true }

            # Window size from the last time (never bigger than the screen)
            $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
            if ($null -ne $cfg.WindowWidth -and $null -ne $cfg.WindowHeight) {
                $ww = [Math]::Min([int]$cfg.WindowWidth, $wa.Width); $wh = [Math]::Min([int]$cfg.WindowHeight, $wa.Height)
                if ($ww -ge $form.MinimumSize.Width -and $wh -ge $form.MinimumSize.Height) { $form.Size = New-Object System.Drawing.Size($ww, $wh) }
            }
            if ($cfg.WindowMaximized -eq $true) { $form.WindowState = [System.Windows.Forms.FormWindowState]::Maximized }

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
    Repair-ContextMenu; Update-PrefixTooltip; Update-SortCombos
    Update-DefaultRuleNames; Update-DefaultFolderNames (Get-CurrentTargetPath); Remove-UnusedDefaultFolders
    Update-TargetPathUI; Rebuild-RulesPanel; Update-UndoButton
    Enable-FolderDrop $form
    $script:ConfigLoaded = $true
}

$form.Add_FormClosed({ Stop-FolderScan })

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

        # Empty request or the same folder = the user just started the app again: bringing the window to front is enough
        if (-not [string]::IsNullOrWhiteSpace($reqFolder) -and (Test-Path -LiteralPath $reqFolder -PathType Container) -and
            (-not $reqFolder.TrimEnd('\').Equals((Get-CurrentSourcePath).TrimEnd('\'), [System.StringComparison]::OrdinalIgnoreCase))) {
            $ans = Show-AppMessage (Get-LocText "IpcLoadNewPrompt" (Format-ShortPath $reqFolder 70)) (Get-LocText "AlreadyRunningTitle") "YesNo" "Question" $form
            if ($ans -eq [System.Windows.Forms.DialogResult]::Yes) { Set-SourceFolder $reqFolder }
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
    if ($fbd.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK) { Set-SourceFolder $fbd.SelectedPath }
    $fbd.Dispose()
})
$btnScanContent.Add_Click({ Invoke-ScanFolderTypes })
$chkSubfolders.Add_CheckedChanged({ if (-not $script:IsUpdatingUI) { Invoke-ScanFolderTypes; Request-DelayedSaveConfig } })

# Recently used folders: the list is filled when it opens
$txtSource.Add_DropDown({
    $script:IsFormattingPath = $true
    try {
        $keep = $txtSource.Text
        $txtSource.Items.Clear()
        foreach ($rf in $script:RecentFolders) { [void]$txtSource.Items.Add($rf) }
        $txtSource.Text = $keep
    } finally { $script:IsFormattingPath = $false }
})
$txtSource.Add_SelectionChangeCommitted({
    $sel = [string]$txtSource.SelectedItem
    if ([string]::IsNullOrWhiteSpace($sel) -or -not [System.IO.Directory]::Exists($sel)) { return }
    Invoke-Later @{ Kind="Source"; Path=$sel }
})
$txtSource.Add_KeyDown({ param($s,$e); if ($e.KeyCode -eq "Enter") { $e.SuppressKeyPress = $true; $form.ActiveControl = $btnBrowseSource } })
$txtSource.Add_Enter({
    $script:IsFormattingPath = $true
    $txtSource.Text = $script:SourcePathFull
    $script:IsFormattingPath = $false
})
$txtSource.Add_Leave({
    $script:SourcePathFull = $txtSource.Text.Trim()
    Set-PathBoxDisplay $script:SourcePathFull $true
    Update-TargetPathUI; Refresh-FolderUI
    if ((Get-ScanKey) -ne $script:LastScannedKey) { Invoke-ScanFolderTypes }
})
$txtSource.Add_TextChanged({
    if ($script:IsFormattingPath) { return }
    $script:SourcePathFull = $txtSource.Text.Trim()
    if ($rdoDestWork.Checked -and (-not $rdoRenameOnly.Checked)) { Set-PathBoxDisplay $script:SourcePathFull $false }
    Request-DelayedSaveConfig
})

$btnBrowseTarget.Add_Click({ Select-TargetFolder })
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

$chkNoSubfolders.Add_CheckedChanged({ Set-OptionsLayout; Set-ResultView; Refresh-FolderUI; Request-DelayedSaveConfig })
# Copy and Move see the same files: only the button text changes, no new scan needed
$rdoCopy.Add_CheckedChanged({
    if ($rdoCopy.Checked) { Update-TargetPathUI; Refresh-FolderUI; Request-DelayedSaveConfig }
})
$rdoMove.Add_CheckedChanged({
    if ($rdoMove.Checked) { Update-TargetPathUI; Refresh-FolderUI; Request-DelayedSaveConfig }
})
$rdoRenameOnly.Add_CheckedChanged({
    if ($script:ConfigLoaded) { Update-TargetPathUI; Refresh-FolderUI; Invoke-ScanFolderTypes; Request-DelayedSaveConfig }
})
$chkPrefixRatio.Add_CheckedChanged({
    if (-not $script:IsUpdatingUI -and $chkPrefixRatio.Enabled) {
        $script:UserPrefixRatioChecked = $chkPrefixRatio.Checked
        Update-RuleCounts
        Request-DelayedSaveConfig
    }
})

$btnAddRule.Add_Click({
    $out = Show-RuleDialog $form
    if ($null -ne $out) {
        if ($out.Mode -eq "ReplaceAll") { $script:Rules.Clear(); foreach ($nr in $out.Rules) { [void]$script:Rules.Add($nr) } }
        else { [void]$script:Rules.Add($out.Rule) }
        Rebuild-RulesPanel; Request-DelayedSaveConfig
    }
})

$btnResetRules.Add_Click({
    if ((Show-AppMessage (Get-LocText "ConfirmResetBuiltinMsg") (Get-LocText "ConfirmResetBuiltinTitle") "YesNo" "Question") -ne [System.Windows.Forms.DialogResult]::Yes) { return }
    $customRules = @($script:Rules | Where-Object { $_.IsCustom })
    $script:Rules.Clear()
    foreach ($dr in (Get-DefaultRules)) {
        # A custom rule with the same range stays instead of the built-in one (both would overlap)
        $same = @($customRules | Where-Object { $_.Op1 -eq $dr.Op1 -and $_.Op2 -eq $dr.Op2 -and [Math]::Abs($_.Val1 - $dr.Val1) -le 1e-6 -and [Math]::Abs($_.Val2 - $dr.Val2) -le 1e-6 })
        if ($same.Count -gt 0) { continue }
        [void]$script:Rules.Add($dr)
        if ($script:FolderPool.IndexOf($dr.TargetFolder) -lt 0) { [void]$script:FolderPool.Add($dr.TargetFolder) }
    }
    foreach ($cr in $customRules) { [void]$script:Rules.Add($cr) }
    Rebuild-RulesPanel
    Request-DelayedSaveConfig
})

$btnSettings.Add_Click({ Show-SettingsDialog $form })
$btnHelp.Add_Click({ Show-HelpDialog $form })
