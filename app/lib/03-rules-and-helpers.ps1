# Sort My Shots - Constants, app state, file/folder helpers, ratio rules and their gap/overlap checks
# Loaded by SortMyShots.ps1 (dot-sourced, shares its variables). Do not run on its own.

$StandardExtensions = @(".jpg", ".jpeg", ".png", ".bmp", ".tif", ".tiff", ".gif")
$RawExtensions      = @(".dng", ".cr2", ".cr3", ".nef", ".nrw", ".arw", ".sr2", ".orf", ".rw2", ".raf", ".pef", ".srw")
$WicExtensions      = @(".heic", ".heif", ".webp", ".avif") + $RawExtensions
$VideoExtensions    = @(".mp4", ".mov", ".m4v", ".3gp", ".avi")
$PhotoExtensions    = $StandardExtensions + $WicExtensions
$SupportedExtensions = $PhotoExtensions + $VideoExtensions

$InvCulture = [System.Globalization.CultureInfo]::InvariantCulture
$Ratio16x9  = 16.0 / 9.0
$Ratio16x10 = 16.0 / 10.0
$Ratio20x9  = 20.0 / 9.0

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
        [PSCustomObject]@{ Id="Standard"; Name=(Get-LocText "RuleUpTo16x10Name"); Op1=">=";  Val1=1.06;       Expr1="1.06"; Op2="<=";   Val2=$Ratio16x10; Expr2="16:10"; Active=$true; IsCustom=$false; TargetFolder=(Get-LocText "RuleUpTo16x10Folder") }
        [PSCustomObject]@{ Id="Wide";     Name=(Get-LocText "RuleWideName");     Op1=">";    Val1=$Ratio16x10; Expr1="16:10"; Op2="<=";  Val2=$Ratio20x9; Expr2="20:9"; Active=$true;  IsCustom=$false; TargetFolder=(Get-LocText "RuleWideFolder") }
        [PSCustomObject]@{ Id="Panorama"; Name=(Get-LocText "RulePanoramaName"); Op1=">";    Val1=$Ratio20x9; Expr1="20:9"; Op2="none"; Val2=999.0;      Expr2="";     Active=$true;  IsCustom=$false; TargetFolder=(Get-LocText "RulePanoramaFolder") }
        [PSCustomObject]@{ Id="All";      Name=(Get-LocText "RuleAllName");      Op1="none"; Val1=1.00;       Expr1="";     Op2="none"; Val2=999.0;      Expr2="";     Active=$false; IsCustom=$false; TargetFolder=(Get-LocText "RuleAllFolder") }
    )
}

$script:IsUpdatingUI = $false
$script:IsFormattingPath = $false
$script:IsRunning = $false
$script:CancelRequested = $false
$script:Rules = New-Object System.Collections.Generic.List[object]
$script:RuleRows = @()
$script:RulesViewShown = $true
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
$script:PrefixDecimalComma = $false   # 1.60_ (dot) by default; 1,60_ is still recognized
$script:StartAfterScan = $false
# Folder levels: what the photos are sorted by ("ratio", "date", "orientation", "type", "kind" = photo or video; levels 2-4 can be "none")
$script:SortBy = "ratio"
$script:SortThenBy = "none"
$script:SortThenBy3 = "none"
$script:SortThenBy4 = "none"
$script:DateFormat = "ym"             # y = 2026, ym = 2026\2026-12, m = 2026-12, d = 2026-12-20, yd = 2026\2026-12-20
$script:DateFormats = @("ym", "m", "y", "yd", "d")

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

# Built-in rules: Id -> text keys of their name and default folder (used for language switching)
$DefaultRuleKeys = @{
    "1_1"      = @("Rule1x1Name", "Rule1x1Folder")
    "Standard" = @("RuleUpTo16x10Name", "RuleUpTo16x10Folder")
    "Wide"     = @("RuleWideName", "RuleWideFolder")
    "Panorama" = @("RulePanoramaName", "RulePanoramaFolder")
    "All"      = @("RuleAllName", "RuleAllFolder")
}
function Get-AllLangValues([string]$Key) {
    return @($script:AvailableLanguages.Values | ForEach-Object { [string]$_.Strings[$Key] } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
}

# A built-in rule whose name was never changed by the user gets the name in the current language.
# Its folder: see Update-DefaultFolderNames.
function Update-DefaultRuleNames {
    foreach ($r in $script:Rules) {
        if ($r.IsCustom -or -not $DefaultRuleKeys.ContainsKey([string]$r.Id)) { continue }
        $nameKey = $DefaultRuleKeys[[string]$r.Id][0]
        if ((Get-AllLangValues $nameKey) -contains $r.Name) { $r.Name = Get-LocText $nameKey }
    }
}

# After a language change the default folders get their name in the new language too, for all rules that use
# them. A folder that already exists in the target keeps its name, otherwise photos would start going elsewhere.
# Done once per change ($script:FolderLanguage is saved), so a name chosen later by the user is never replaced.
$script:FolderLanguage = ""
function Update-DefaultFolderNames([string]$TargetRoot) {
    if ($script:FolderLanguage -eq $script:ActiveLangCode) { return }
    foreach ($id in $DefaultRuleKeys.Keys) {
        $key = $DefaultRuleKeys[$id][1]; $new = Get-LocText $key
        foreach ($old in (Get-AllLangValues $key)) {
            if ($old -eq $new) { continue }
            $users = @($script:Rules | Where-Object { $_.TargetFolder -eq $old })
            if (@($users | Where-Object { [string]$_.Id -eq $id -and -not $_.IsCustom }).Count -eq 0) { continue }
            if (-not [string]::IsNullOrWhiteSpace($TargetRoot) -and [System.IO.Directory]::Exists((Join-Path $TargetRoot $old))) { continue }
            foreach ($r in $users) { $r.TargetFolder = $new }
            $i = $script:FolderPool.IndexOf($old)
            if ($script:FolderPool.IndexOf($new) -ge 0) { if ($i -ge 0) { $script:FolderPool.RemoveAt($i) } }
            elseif ($i -ge 0) { $script:FolderPool[$i] = $new }
            else { [void]$script:FolderPool.Add($new) }
        }
    }
    $script:FolderLanguage = $script:ActiveLangCode
}

# Older versions added the default folders of every language to the folder list on each refresh.
# Default folder names that no rule uses are removed from the list (folders on disk are not touched).
function Remove-UnusedDefaultFolders {
    $defaults = @()
    foreach ($k in $DefaultRuleKeys.Values) { $defaults += Get-AllLangValues $k[1] }
    for ($i = $script:FolderPool.Count - 1; $i -ge 0; $i--) {
        if ($script:FolderPool.Count -le 1) { break }
        $fn = $script:FolderPool[$i]
        $used = @($script:Rules | Where-Object { $_.TargetFolder -eq $fn }).Count -gt 0
        if (-not $used -and ($defaults -contains $fn)) { $script:FolderPool.RemoveAt($i) }
    }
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

# WinForms treats "&" in a label/button text as a keyboard shortcut marker and hides it ("Rules & folders" -> "Rules  folders")
function Disable-Mnemonics($Container) {
    foreach ($ctrl in $Container.Controls) {
        if ($ctrl -is [System.Windows.Forms.Label] -or $ctrl -is [System.Windows.Forms.ButtonBase]) { $ctrl.UseMnemonic = $false }
        if ($ctrl.HasChildren) { Disable-Mnemonics $ctrl }
    }
}

function Clear-DialogTextSelection($FormControl, $FocusTarget) {
    Disable-Mnemonics $FormControl
    if ($null -ne $FocusTarget) {
        $FormControl.ActiveControl = $FocusTarget
        $FocusTarget.Focus()
    }
    Clear-ContainerTextSelection $FormControl
}

# ==============================================================================
# Formatted text (RTF) for the help and the confirmation dialog
# ==============================================================================
# Colors: cf1 normal text, cf2 headings, cf3 secondary text, cf4 warning, cf5 strong value
function Get-RtfHeader {
    $hdr = $script:Theme.Link; $warn = $script:Theme.WarnBarText; $strong = $script:Theme.TextPrimary
    $script:RtfFonts = @("Segoe UI", "Segoe UI Semibold")   # a RichTextBox cannot smooth the bundled fonts
    $tbl = ""
    foreach ($c in @($script:Theme.TextPrimary, $hdr, $script:Theme.TextSecondary, $warn, $strong)) { $tbl += "\red$($c.R)\green$($c.G)\blue$($c.B);" }
    return "{\rtf1\ansi\deff0{\fonttbl{\f0\fnil $($script:RtfFonts[0]);}{\f1\fnil $($script:RtfFonts[1]);}}{\colortbl ;$tbl}\viewkind4\uc1"
}

# Escapes text for RTF; every character outside ASCII becomes \uN? (diacritics, arrows, bullets)
function ConvertTo-RtfText([string]$Text) {
    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $Text.ToCharArray()) {
        $code = [int]$ch
        if ($ch -eq '\' -or $ch -eq '{' -or $ch -eq '}') { [void]$sb.Append('\').Append($ch) }
        elseif ($code -eq 10) { [void]$sb.Append('\line ') }
        elseif ($code -eq 13) { }
        elseif ($code -eq 9) { [void]$sb.Append('\tab ') }
        elseif ($code -eq 0x2022) { [void]$sb.Append('\bullet ') }   # the old RichTextBox draws only Central European characters via \u
        elseif ($code -gt 127) { $n = if ($code -gt 32767) { $code - 65536 } else { $code }; [void]$sb.Append('\u').Append($n).Append('?') }
        else { [void]$sb.Append($ch) }
    }
    return $sb.ToString()
}

function Save-AppState([bool]$Running) {
    try {
        $st = [ordered]@{ Pid = $PID; IsRunning = $Running } | ConvertTo-Json
        [System.IO.File]::WriteAllText($IpcStatePath, $st, (New-Object System.Text.UTF8Encoding $false))
    } catch {}
}

# Window icon from app\SortMyShots.ico (made by tools\make-icon.ps1). Without the file the windows show no icon.
function Initialize-AppIcon {
    $script:WindowIcon = $null
    if (Test-Path -LiteralPath $IconPath) {
        try { $script:WindowIcon = New-Object System.Drawing.Icon($IconPath) } catch { Write-ErrorLog "Icon could not be loaded: $($_.Exception.Message)" }
    }
}

# The error log keeps history across runs. Each run/undo sets a header that is written
# only together with its first error, and the file is trimmed when it grows over 2 MB.
$script:PendingLogHeader = ""
function Start-ErrorLogSection([string]$Title) {
    $script:PendingLogHeader = "`r`n===== $Title  $((Get-Date).ToString('yyyy-MM-dd HH:mm:ss')) ====="
}
function Write-ErrorLog([string]$Message) {
    try {
        if ((Test-Path -LiteralPath $LogPath) -and ((Get-Item -LiteralPath $LogPath).Length -gt 2MB)) {
            $all = [System.IO.File]::ReadAllText($LogPath)
            [System.IO.File]::WriteAllText($LogPath, "[...]`r`n" + $all.Substring($all.Length - 1MB), (New-Object System.Text.UTF8Encoding $true))
        }
        if ($script:PendingLogHeader) {
            Add-Content -LiteralPath $LogPath -Value $script:PendingLogHeader -Encoding UTF8
            $script:PendingLogHeader = ""
        }
        Add-Content -LiteralPath $LogPath -Value "[$((Get-Date).ToString('yyyy-MM-dd HH:mm:ss'))] $Message" -Encoding UTF8
    } catch {}
}

# Writes a text file so that a crash in the middle never leaves a half-written file behind:
# the text goes to "<file>.tmp" first and then replaces the original in one step.
function Write-TextFileAtomic([string]$Path, [string]$Text) {
    $tmp = "$Path.tmp"
    [System.IO.File]::WriteAllText($tmp, $Text, (New-Object System.Text.UTF8Encoding $true))
    if ([System.IO.File]::Exists($Path)) {
        try { [System.IO.File]::Replace($tmp, $Path, $null) }
        catch { [System.IO.File]::Copy($tmp, $Path, $true); [System.IO.File]::Delete($tmp) }
    } else {
        [System.IO.File]::Move($tmp, $Path)
    }
}

# Creates a folder including missing parent folders and records every folder it created
# (top-down), so that Undo can remove all of them again (deepest first).
function New-DirectoryTracked([string]$Path, $CreatedList) {
    if ([System.IO.Directory]::Exists($Path)) { return }
    $missing = New-Object System.Collections.Generic.List[string]
    $p = $Path.TrimEnd('\')
    while (-not [string]::IsNullOrEmpty($p) -and -not [System.IO.Directory]::Exists($p)) {
        $missing.Insert(0, $p)
        $p = [System.IO.Path]::GetDirectoryName($p)
    }
    [void][System.IO.Directory]::CreateDirectory($Path)
    foreach ($m in $missing) { if ($CreatedList -notcontains $m) { [void]$CreatedList.Add($m) } }
}

# True for files inside the hidden backup folder of overwritten files (never sorted again)
function Test-InBackupDir([string]$DirPath) {
    foreach ($p in $BackupDirPrefixes) { if ($DirPath.IndexOf("\$p", [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { return $true } }
    return $false
}

# Sends a file to the Recycle Bin. Returns $false if it was not possible (the file stays where it is).
function Send-ToRecycleBin([string]$Path) {
    try {
        Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction SilentlyContinue
        [Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($Path, [Microsoft.VisualBasic.FileIO.UIOption]::OnlyErrorDialogs, [Microsoft.VisualBasic.FileIO.RecycleOption]::SendToRecycleBin)
        return $true
    } catch {
        Write-ErrorLog "Could not move to Recycle Bin '$Path': $($_.Exception.Message)"
        return $false
    }
}

# Removes the folder (and its empty parents up to the backup root) if they are empty
function Remove-EmptyBackupDirs([string]$FilePath) {
    $d = [System.IO.Path]::GetDirectoryName($FilePath)
    while (-not [string]::IsNullOrEmpty($d) -and (Test-InBackupDir $d)) {
        try {
            if ([System.IO.Directory]::Exists($d) -and [System.IO.Directory]::GetFileSystemEntries($d).Count -eq 0) { [System.IO.Directory]::Delete($d) } else { break }
        } catch { break }
        $leaf = [System.IO.Path]::GetFileName($d)
        if (@($BackupDirPrefixes | Where-Object { $leaf.StartsWith($_, [System.StringComparison]::OrdinalIgnoreCase) }).Count -gt 0) { break }
        $d = [System.IO.Path]::GetDirectoryName($d)
    }
}

# Called before a new action replaces the Undo history: backups of overwritten files from the
# previous action can no longer be restored by Undo, so they go to the Recycle Bin (not deleted).
function Clear-PreviousUndoBackups {
    if (-not (Test-Path -LiteralPath $UndoPath)) { return }
    try { $prev = (Get-Content -LiteralPath $UndoPath -Raw -Encoding UTF8) | ConvertFrom-Json } catch { return }
    if ($null -eq $prev -or $null -eq $prev.Operations) { return }
    foreach ($op in @($prev.Operations)) {
        $bp = [string]$op.BackupPath
        if ([string]::IsNullOrWhiteSpace($bp) -or -not (Test-Path -LiteralPath $bp)) { continue }
        if (Send-ToRecycleBin $bp) { Remove-EmptyBackupDirs $bp }
    }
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

# Edit files (.xmp) that belong to a photo: "IMG_1.dng.xmp" always, "IMG_1.xmp" too. When a RAW and a JPG share
# the name, "IMG_1.xmp" belongs to the RAW file (Lightroom / Camera Raw keep the edits of a JPG inside the JPG).
function Get-SidecarFiles([System.IO.FileInfo]$Photo) {
    $full = $Photo.FullName + ".xmp"
    if ([System.IO.File]::Exists($full)) { [PSCustomObject]@{ Path=$full; Ext=".xmp"; FullName=$true } }
    $base = Join-Path $Photo.DirectoryName ([System.IO.Path]::GetFileNameWithoutExtension($Photo.Name))
    if (-not [System.IO.File]::Exists($base + ".xmp")) { return }
    $ext = $Photo.Extension.ToLowerInvariant()
    if ($RawExtensions -notcontains $ext) {
        # A video leaves it to any photo of the same name (iPhone Live Photo: IMG_1.HEIC + IMG_1.MOV)
        foreach ($re in $(if ($VideoExtensions -contains $ext) { $PhotoExtensions } else { $RawExtensions })) { if ([System.IO.File]::Exists($base + $re)) { return } }
    }
    [PSCustomObject]@{ Path=($base + ".xmp"); Ext=".xmp"; FullName=$false }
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

# Ratio for people: well-known ratios by name (16:9, 4:3...), other values as a number with the
# decimal separator of the app language (1,06). Format-Num stays for values put into edit boxes.
$script:KnownRatios = @(
    @{ V=1.0; T="1:1" }, @{ V=1.25; T="5:4" }, @{ V=(4.0/3.0); T="4:3" }, @{ V=1.5; T="3:2" }, @{ V=1.6; T="16:10" }, @{ V=(5.0/3.0); T="5:3" },
    @{ V=(16.0/9.0); T="16:9" }, @{ V=2.0; T="2:1" }, @{ V=(20.0/9.0); T="20:9" }, @{ V=(21.0/9.0); T="21:9" }, @{ V=3.0; T="3:1" }
)
function Format-Decimal([double]$V, [string]$Pattern = "0.####") {
    $s = $V.ToString($Pattern, $InvCulture)
    $sep = Get-LocText "DecimalSep"
    if ($sep -eq ",") { $s = $s.Replace('.', ',') }
    return $s
}
function Format-Ratio([double]$V) {
    if ($V -ge 999.0) { return "∞" }
    foreach ($k in $script:KnownRatios) { if ([Math]::Abs($V - $k.V) -le 0.0006) { return $k.T } }
    return (Format-Decimal $V "0.0###")
}
function Format-Op([string]$Op) {
    switch ($Op) { ">=" { return "≥" } "<=" { return "≤" } default { return $Op } }
}

# Plural forms: some languages use different words for 1, 2-4 and 5+ (keys Photos1 / Photos2to4 / Photos5)
# -Object: count used after a verb, where some languages need another form for 1 (key Photos1Obj)
# With videos among the chosen types it says "files" (keys Files1...), otherwise "photos".
$script:HasVideo = $false
function Format-PhotoCount([int]$N, [switch]$Object, [bool]$AsFiles = $script:HasVideo) {
    $key = if ($N -eq 1) { if ($Object) { "Photos1Obj" } else { "Photos1" } } elseif ($N -ge 2 -and $N -le 4) { "Photos2to4" } else { "Photos5" }
    if ($AsFiles) { $key = $key.Replace("Photos", "Files") }
    return (Get-LocText $key (Format-Count $N))
}
# 17511 -> "17 511" (hard spaces, the same in every language)
function Format-Count([int]$N) { if ($N -lt 1000) { return [string]$N }; return $N.ToString("#,0", $InvCulture).Replace(",", [string][char]0x00A0) }

# Headline that speaks about photos, or about files when videos are among them (key + "Files")
function Get-MediaText([string]$Key, $Arg = "") { return (Get-LocText $(if ($script:HasVideo) { $Key + "Files" } else { $Key }) $Arg) }

function Format-FileSize([double]$Bytes) {
    if ($Bytes -ge 1GB) { return ((Format-Decimal ($Bytes / 1GB) "0.0") + " GB") }
    return ((Format-Decimal ([Math]::Ceiling($Bytes / 1MB)) "0") + " MB")
}

# Copies or moves one file. Big ones (videos) go in the background, so the window does not freeze meanwhile.
function Invoke-FileTransfer([string]$From, [string]$To, [bool]$Move) {
    if (([System.IO.FileInfo]::new($From)).Length -lt 30MB) {
        if ($Move) { Move-Item -LiteralPath $From -Destination $To -ErrorAction Stop } else { Copy-Item -LiteralPath $From -Destination $To -ErrorAction Stop }
        return
    }
    $ps = [powershell]::Create()
    try {
        [void]$ps.AddScript({ param($f, $t, $mv) if ($mv) { [System.IO.File]::Move($f, $t) } else { [System.IO.File]::Copy($f, $t) } }).AddArgument($From).AddArgument($To).AddArgument($Move)
        $job = $ps.BeginInvoke()
        while (-not $job.AsyncWaitHandle.WaitOne(20)) { [System.Windows.Forms.Application]::DoEvents() }
        [void]$ps.EndInvoke($job)
        if ($ps.Streams.Error.Count -gt 0) { throw $ps.Streams.Error[0].Exception }
    } finally { $ps.Dispose() }
}

# Presets: named ways of sorting (levels, date folders, ratio in the name). The built-in ones have an Id with a text
# in the language files; Name is filled in when the user renames them.
$script:Presets = New-Object System.Collections.Generic.List[object]
$script:PresetId = "ratio"   # the last chosen one
function New-Preset([string]$Id, [string]$Name, [string[]]$Levels, [string]$DateFormat, [bool]$Prefix) {
    return [PSCustomObject]@{ Id=$Id; Name=$Name; Levels=@($Levels); DateFormat=$DateFormat; Prefix=$Prefix }
}
function Get-DefaultPresets {
    New-Preset "videos" "" @("kind") "" $false
    New-Preset "years" "" @("date") "y" $false
    New-Preset "months" "" @("date") "ym" $false
    New-Preset "orientation" "" @("orientation") "" $false
    New-Preset "ratio" "" @("ratio") "" $true
}
function Get-PresetName($Preset) { if ($Preset.Name) { return $Preset.Name }; return (Get-LocText "Preset_$($Preset.Id)") }
# Two settings are the same when this text is the same (the date format matters only with a date level)
function Get-PresetKey([string[]]$Levels, [string]$DateFormat, [bool]$Prefix) { return ("{0}|{1}|{2}" -f ($Levels -join ","), $(if ($Levels -contains "date") { $DateFormat } else { "" }), $Prefix) }
foreach ($p in (Get-DefaultPresets)) { $script:Presets.Add($p) }

# "12 folders"; with "TitleFolders" as the key the headline of the result
function Format-FolderCount([int]$N, [string]$Key = "Folders") { return (Get-LocText ($Key + $(if ($N -eq 1) { "1" } elseif ($N -ge 2 -and $N -le 4) { "2to4" } else { "5" })) (Format-Count $N)) }

# Remaining time while sorting: "about 1 min 05 s" (empty until there is enough data for an estimate)
function Format-Eta($Stopwatch, [int]$Done, [int]$Total) {
    if ($Done -lt 3 -or $Stopwatch.Elapsed.TotalSeconds -lt 2 -or $Done -ge $Total) { return "" }
    $left = [int]([Math]::Ceiling($Stopwatch.Elapsed.TotalSeconds / $Done * ($Total - $Done)))
    $t = if ($left -lt 60) { "$left s" } else { "{0} min {1:00} s" -f [int][Math]::Floor($left / 60), ($left % 60) }
    return (Get-LocText "EtaLeft" $t)
}

# Image info read during the folder scan is kept for the whole session (path + size + time
# must match), so the sorting itself and repeated scans do not read the same files again.
$script:RatioCache = @{}
function Get-ImageInfoCached([System.IO.FileInfo]$File) {
    $c = $script:RatioCache[$File.FullName]
    if ($null -ne $c -and $c.Len -eq $File.Length -and $c.Ticks -eq $File.LastWriteTimeUtc.Ticks -and $c.W -gt 0) { return $c }
    $inf = Read-ImageInfo $File.FullName ($StandardExtensions -contains $File.Extension.ToLowerInvariant())
    $c = [PSCustomObject]@{ Len=$File.Length; Ticks=$File.LastWriteTimeUtc.Ticks; W=$inf.W; H=$inf.H; Date=$inf.Date }
    $script:RatioCache[$File.FullName] = $c
    return $c
}

# Date in a file name as phones and WhatsApp write it: IMG_20261220_101500.jpg, IMG-20261220-WA0001.jpg,
# 2026-12-20 10.15.jpg. Returns "yyyy-MM-dd" or "". Self-contained: also used by the background scan.
function Get-DateFromName([string]$FileName) {
    $m = [regex]::Match($FileName, '(?<!\d)((?:19|20)\d\d)([-_.]?)(0[1-9]|1[0-2])\2(0[1-9]|[12]\d|3[01])(?!\d)')
    if (-not $m.Success) { return "" }
    $d = [DateTime]::MinValue
    $s = $m.Groups[1].Value + "-" + $m.Groups[3].Value + "-" + $m.Groups[4].Value
    if (-not [DateTime]::TryParseExact($s, "yyyy-MM-dd", [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$d)) { return "" }
    if ($d -gt [DateTime]::Today.AddDays(1)) { return "" }
    return $s
}

# ==============================================================================
# Folder levels (sort by / then by)
# ==============================================================================
function Get-ActiveSortLevels {
    $res = @()
    foreach ($lv in @($script:SortBy, $script:SortThenBy, $script:SortThenBy3, $script:SortThenBy4)) {
        if ($lv -and $lv -ne "none" -and ($res -notcontains $lv)) { $res += $lv }
    }
    return $res
}
function Test-SortUses([string]$Key) { return ((Get-ActiveSortLevels) -contains $Key) }

# Portrait / landscape / square (the square limit is the same as in the default "1x1 Square" rule)
function Get-OrientationKey([double]$W, [double]$H) {
    if ($W -le 0 -or $H -le 0) { return "" }
    if (([Math]::Max($W, $H) / [Math]::Min($W, $H)) -lt 1.06) { return "Square" }
    if ($H -gt $W) { return "Portrait" }
    return "Landscape"
}

function Format-DateFolder([string]$Date, [string]$Format = $script:DateFormat) {
    if ($Date.Length -lt 10) { return (Get-LocText "FolderNoDate") }
    $y = $Date.Substring(0, 4); $m = $Date.Substring(0, 7)
    switch ($Format) { "y" { return $y } "m" { return $m } "d" { return $Date } "yd" { return "$y\$Date" } default { return "$y\$m" } }
}

# Folder of one photo relative to the target, e.g. "2026\2026-12\Panorama"
function Get-LevelPath([string]$RuleFolder, [string]$Orientation, [string]$Date, [string]$Ext = "", $Levels = $null) {
    $parts = @()
    if ($null -eq $Levels) { $Levels = Get-ActiveSortLevels }
    foreach ($lv in $Levels) {
        switch ($lv) {
            "kind"        { $parts += (Get-LocText $(if ($VideoExtensions -contains $Ext.ToLowerInvariant()) { "FolderVideos" } else { "FolderPhotos" })) }
            "ratio"       { $parts += $RuleFolder.Trim() }
            "date"        { $parts += (Format-DateFolder $Date) }
            "orientation" { if ($Orientation) { $parts += (Get-LocText "Folder$Orientation") } }
            "type"        { if ($Ext) { $parts += $Ext.TrimStart('.').ToUpperInvariant() } }
        }
    }
    return ($parts -join '\')
}

# Ratio prefix in file names: "1,40_name.jpg" (decimal comma, default) or "1.40_name.jpg" (setting PrefixDecimalComma)
function Format-RatioPrefix([double]$Ratio) {
    $s = $Ratio.ToString("0.00", $InvCulture)
    if ($script:PrefixDecimalComma) { $s = $s.Replace('.', ',') }
    return ($s + "_")
}
function Split-RatioPrefix([string]$FileName) {
    # Both separators are recognized, so files prefixed by an older version are never prefixed twice
    $m = [regex]::Match($FileName, '^(\d+[.,]\d{2}_)(.+)$')
    if ($m.Success) {
        return [PSCustomObject]@{ HasPrefix=$true; Prefix=$m.Groups[1].Value; RestName=$m.Groups[2].Value }
    }
    return [PSCustomObject]@{ HasPrefix=$false; Prefix=""; RestName=$FileName }
}
# "1,40_" and "1.40_" mean the same ratio
function Test-SameRatioPrefix([string]$A, [string]$B) { return ($A.Replace(',', '.') -eq $B.Replace(',', '.')) }

function Clone-Rule($R) {
    return [PSCustomObject]@{ Id=$R.Id; Name=$R.Name; Op1=$R.Op1; Val1=$R.Val1; Expr1=$R.Expr1; Op2=$R.Op2; Val2=$R.Val2; Expr2=$R.Expr2; Active=$R.Active; IsCustom=$R.IsCustom; TargetFolder=$R.TargetFolder }
}
function Test-IsAllRatiosRule($Rule) { return ($Rule.Op1 -eq "none" -and $Rule.Op2 -eq "none") }

function Format-RuleCondition($Rule) {
    if ($Rule.Op1 -eq "=") { return "= $(Format-Ratio $Rule.Val1)" }
    if (Test-IsAllRatiosRule $Rule) { return (Get-LocText "CondAllRatios") }
    $p = @()
    if ($Rule.Op1 -ne "none") { $p += "$(Format-Op $Rule.Op1) $(Format-Ratio $Rule.Val1)" }
    if ($Rule.Op2 -ne "none") { $p += "$(Format-Op $Rule.Op2) $(Format-Ratio $Rule.Val2)" }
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

# Size (as displayed) and date of a video (MP4, MOV, M4V, 3GP, AVI), read straight from its header: no codec is needed.
# The date in the file name wins, because an edited or re-saved video carries the date of the export. Then comes the
# local time written by iPhones and editors, then the creation time: UTC in MP4 files, local time in the MOV files of
# cameras (Canon, Nikon) and in AVI. Throws when there is no picture. Self-contained: also used by the background scan.
function Read-VideoInfo([string]$FilePath) {
    $latin = [System.Text.Encoding]::GetEncoding(28591); $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $fs = [System.IO.File]::Open($FilePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
    try {
        $w = 0.0; $h = 0.0; $iso = ""; $made = [DateTime]::MinValue
        $read = { param([long]$Pos, [int]$Count)
            $b = New-Object byte[] $Count; $fs.Position = $Pos; $n = 0
            while ($n -lt $Count) { $k = $fs.Read($b, $n, $Count - $n); if ($k -le 0) { break }; $n += $k }
            return , $b
        }
        $u32 = { param($B, [int]$O) return ($B[$O] * 16777216.0 + $B[$O + 1] * 65536.0 + $B[$O + 2] * 256.0 + $B[$O + 3]) }
        $head = & $read 0 12
        if ($latin.GetString($head, 0, 4) -eq "RIFF") {
            $b = & $read 0 ([int][Math]::Min(65536, $fs.Length)); $t = $latin.GetString($b)
            $a = $t.IndexOf("avih")
            if ($a -gt 0 -and $b.Length -ge $a + 48) { $w = [double][BitConverter]::ToUInt32($b, $a + 40); $h = [double][BitConverter]::ToUInt32($b, $a + 44) }
            $m = [regex]::Match($t, 'IDIT.{4}\w{3} (\w{3}) +(\d+) \d\d:\d\d:\d\d (\d{4})', [System.Text.RegularExpressions.RegexOptions]::Singleline)
            if ($m.Success) { [void][DateTime]::TryParseExact(("{0} {1} {2}" -f $m.Groups[1].Value, $m.Groups[2].Value, $m.Groups[3].Value), "MMM d yyyy", $inv, [System.Globalization.DateTimeStyles]::None, [ref]$made) }
            else {
                $m = [regex]::Match($t, '(\d{4})[:/-](\d\d)[:/-](\d\d) \d\d:\d\d')
                if ($m.Success) { $iso = $m.Groups[1].Value + "-" + $m.Groups[2].Value + "-" + $m.Groups[3].Value }
            }
        } else {
            # Boxes inside a range of the file: Type, Pos and End of the content
            $boxes = { param([long]$Pos, [long]$End)
                while ($Pos + 8 -le $End) {
                    $b = & $read $Pos 16; $size = & $u32 $b 0; $hd = 8
                    if ($size -eq 1) { $size = (& $u32 $b 8) * 4294967296.0 + (& $u32 $b 12); $hd = 16 } elseif ($size -eq 0) { $size = $End - $Pos }
                    if ($size -lt $hd) { return }
                    [PSCustomObject]@{ Type=$latin.GetString($b, 4, 4); Pos=($Pos + $hd); End=[long][Math]::Min($End, $Pos + $size) }
                    $Pos += [long]$size
                }
            }
            $utc = ($latin.GetString($head, 4, 4) -eq "ftyp" -and $latin.GetString($head, 8, 4) -ne "qt  ")
            $moov = & $boxes 0 $fs.Length | Where-Object { $_.Type -eq "moov" } | Select-Object -First 1
            if ($null -eq $moov) { throw "No video header (moov) found" }
            foreach ($x in @(& $boxes $moov.Pos $moov.End)) {
                if ($x.Type -eq "mvhd") {
                    $b = & $read $x.Pos 12
                    $sec = if ($b[0] -eq 1) { (& $u32 $b 4) * 4294967296.0 + (& $u32 $b 8) } else { & $u32 $b 4 }
                    if ($sec -gt 0 -and $sec -lt 1e10) {
                        $made = ([DateTime]::new(1904, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)).AddSeconds($sec)
                        if ($utc) { $made = $made.ToLocalTime() }
                    }
                } elseif ($x.Type -eq "trak") {
                    $k = & $boxes $x.Pos $x.End | Where-Object { $_.Type -eq "tkhd" } | Select-Object -First 1
                    if ($null -eq $k) { continue }
                    $b = & $read $k.Pos 96; $o = if ($b[0] -eq 1) { 52 } else { 40 }
                    $tw = (& $u32 $b ($o + 36)) / 65536; $th = (& $u32 $b ($o + 40)) / 65536
                    if ($tw * $th -le $w * $h) { continue }
                    # Turned by 90 or 270 degrees: the picture matrix has zeros on its diagonal
                    if ((& $u32 $b $o) -eq 0 -and (& $u32 $b ($o + 4)) -ne 0) { $w = $th; $h = $tw } else { $w = $tw; $h = $th }
                } elseif (($x.Type -eq "meta" -or $x.Type -eq "udta") -and -not $iso) {
                    $t = $latin.GetString((& $read $x.Pos ([int][Math]::Min(262144, $x.End - $x.Pos))))
                    $m = [regex]::Match($t, '(\d{4}-\d\d-\d\d)T\d\d:\d\d:\d\d')
                    if ($m.Success) { $iso = $m.Groups[1].Value }
                }
            }
        }
        if ($w -le 0 -or $h -le 0) { throw "The size of the video was not found" }
        $date = Get-DateFromName ([System.IO.Path]::GetFileName($FilePath))
        if (-not $date) {
            # Zero or future dates (camera with a wrong clock) count as unknown
            $d = [DateTime]::MinValue
            if (-not ($iso -and [DateTime]::TryParseExact($iso, "yyyy-MM-dd", $inv, [System.Globalization.DateTimeStyles]::None, [ref]$d))) { $d = $made }
            if ($d.Year -ge 1990 -and $d -le [DateTime]::Today.AddDays(1)) { $date = $d.ToString("yyyy-MM-dd", $inv) }
        }
        return [PSCustomObject]@{ W=[Math]::Round($w); H=[Math]::Round($h); Date=$date }
    } finally { $fs.Dispose() }
}

# Size (as displayed: a photo rotated by its EXIF tag has width and height swapped) and date taken ("yyyy-MM-dd" or "").
# Throws when the image cannot be opened (e.g. a missing codec). Self-contained: also used by the background scan.
function Read-ImageInfo([string]$FilePath, [bool]$UseGdi) {
    if ($FilePath -match '\.(mp4|mov|m4v|3gp|avi)$') { return (Read-VideoInfo $FilePath) }
    if ($FilePath -match '\.tiff?$') { $UseGdi = $false }   # GDI+ does not see the date taken in TIFF files
    $fs = $null; $img = $null; $rot = 1; $raw = ""
    try {
        $fs = [System.IO.File]::Open($FilePath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        if ($UseGdi) {
            $img = [System.Drawing.Image]::FromStream($fs, $false, $false)
            $w = [double]$img.Width; $h = [double]$img.Height
            $ids = $img.PropertyIdList
            if ($ids -contains 274) { try { $rot = [int][BitConverter]::ToUInt16($img.GetPropertyItem(274).Value, 0) } catch {} }
            foreach ($id in 36867, 36868) {
                if (-not $raw -and $ids -contains $id) { try { $raw = [System.Text.Encoding]::ASCII.GetString($img.GetPropertyItem($id).Value) } catch {} }
            }
        } else {
            $dec = [System.Windows.Media.Imaging.BitmapDecoder]::Create($fs, [System.Windows.Media.Imaging.BitmapCreateOptions]::DelayCreation, [System.Windows.Media.Imaging.BitmapCacheOption]::None)
            $fr = $dec.Frames[0]; $w = [double]$fr.PixelWidth; $h = [double]$fr.PixelHeight
            $md = $null; try { $md = $fr.Metadata } catch {}
            if ($null -ne $md) {
                try { $v = $md.GetQuery("/ifd/{ushort=274}"); if ($null -ne $v) { $rot = [int]$v } } catch {}
                foreach ($q in "/ifd/exif/{ushort=36867}", "/ifd/exif/{ushort=36868}") {
                    if (-not $raw) { try { $raw = [string]$md.GetQuery($q) } catch {} }
                }
            }
        }
        if ($rot -ge 5 -and $rot -le 8) { $t = $w; $w = $h; $h = $t }
        # "2026:12:20 10:15:00" - empty, zero or future dates (camera with a wrong clock) count as unknown
        $date = ""; $d = [DateTime]::MinValue
        $m = [regex]::Match($raw, '^\s*(\d{4})[:\-/.](\d\d)[:\-/.](\d\d)')
        if ($m.Success) {
            $s = $m.Groups[1].Value + "-" + $m.Groups[2].Value + "-" + $m.Groups[3].Value
            if ([DateTime]::TryParseExact($s, "yyyy-MM-dd", [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$d) -and
                $d.Year -ge 1900 -and $d -le [DateTime]::Today.AddDays(1)) { $date = $s }
        }
        return [PSCustomObject]@{ W=$w; H=$h; Date=$date }
    } finally {
        if ($null -ne $img) { $img.Dispose() }
        if ($null -ne $fs) { $fs.Dispose() }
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
        $gTxt = if ($gapLimit -ge 999.0) { Get-LocText "NoGapDefinedRule" } else { "≥ 1:1 $(Get-LocText 'CondAnd') ≤ $(Format-Ratio $gapLimit)" }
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
            $targetList.Add([PSCustomObject]@{ Text="= $(Format-Ratio $first.A)"; Min=$first.A; Max=$first.A; IsPoint=$true; Rules=$first.Rules })
        } else {
            $lOp = if ($first.IsPoint) { ">=" } else { ">" }
            $rOp = if ($last.B -ge 999.0) { "none" } elseif ($last.IsPoint) { "<=" } else { "<" }
            $txt = "$(Format-Op $lOp) $(Format-Ratio $first.A)"
            if ($rOp -ne "none") { $txt += " $(Get-LocText 'CondAnd') $(Format-Op $rOp) $(Format-Ratio $last.B)" }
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
                [void]$copy.Add($sp); [void]$changes.Add((Get-LocText "HealSplit" $o.Name (Format-Ratio $v)))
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
