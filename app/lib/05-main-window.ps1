# Photo Ratio Sorter - Main window controls
# Loaded by PhotoRatioSorter.ps1 (dot-sourced, shares its variables). Do not run on its own.

# ==============================================================================
# Main window: settings in the left column, the result and the main button in the right one.
# The left column has a fixed width, the right one takes the rest of the window.
# ==============================================================================
Initialize-AppIcon
Save-AppState $false

$form = New-Object System.Windows.Forms.Form -Property @{
    Text="$(Get-LocText 'AppTitle')  v$AppVersion"; Size="1000,720"; MinimumSize="1000,690"; StartPosition="CenterScreen"
    FormBorderStyle="Sizable"; MaximizeBox=$true; Font=New-Object System.Drawing.Font("Segoe UI",9)
    BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
}
if ($null -ne $script:WindowIcon) { $form.Icon = $script:WindowIcon }
$script:MainForm = $form
$toolTip = New-Object System.Windows.Forms.ToolTip

Set-DialogDarkTitle $form

$fontBold  = New-Object System.Drawing.Font("Segoe UI",9,[System.Drawing.FontStyle]::Bold)
$fontHead  = New-Object System.Drawing.Font("Segoe UI Semibold",10)
$fontTitle = New-Object System.Drawing.Font("Segoe UI Semibold",14)
$fontIcon  = New-Object System.Drawing.Font("Segoe MDL2 Assets",10)

# Colors used only by this window
$isDk = $script:Theme.IsDark
$script:LinkColor  = if ($isDk) { [System.Drawing.Color]::FromArgb(125,185,255) } else { [System.Drawing.Color]::FromArgb(10,92,173) }
$script:FieldBg    = if ($isDk) { [System.Drawing.Color]::FromArgb(55,55,55) } else { [System.Drawing.Color]::White }
$script:FieldLine  = if ($isDk) { [System.Drawing.Color]::FromArgb(120,120,120) } else { [System.Drawing.Color]::FromArgb(161,161,170) }
$script:SegTrack   = if ($isDk) { [System.Drawing.Color]::FromArgb(50,50,50) } else { [System.Drawing.Color]::FromArgb(226,228,232) }
$script:SegOn      = if ($isDk) { [System.Drawing.Color]::FromArgb(92,92,92) } else { [System.Drawing.Color]::White }
$script:BarColor   = if ($isDk) { [System.Drawing.Color]::FromArgb(98,112,130) } else { [System.Drawing.Color]::FromArgb(185,195,207) }
$script:BarWarn    = if ($isDk) { [System.Drawing.Color]::FromArgb(180,98,45) } else { [System.Drawing.Color]::FromArgb(240,162,107) }

# Text button without a frame. -Icon = a glyph from Segoe MDL2 Assets (part of Windows 10/11)
function New-QuietButton([string]$Text, [string]$Loc, [string]$Size, $Back, [switch]$Icon) {
    $b = New-Object System.Windows.Forms.Button -Property @{ Text=$Text; Location=$Loc; Size=$Size; FlatStyle="Flat"; BackColor=$Back; ForeColor=$script:LinkColor; Cursor="Hand"; TextAlign="MiddleLeft" }
    $b.FlatAppearance.BorderSize = 0
    $b.FlatAppearance.MouseOverBackColor = $script:Theme.ButtonHover
    if ($Icon) { $b.Font = $fontIcon; $b.TextAlign = "MiddleCenter"; $b.ForeColor = $script:Theme.TextSecondary }
    return $b
}
# One of the choices next to each other; the chosen one is raised from the track
function New-SegmentButton([string]$Text, [string]$Loc, [string]$Size) {
    $r = New-Object System.Windows.Forms.RadioButton -Property @{
        Text=$Text; Location=$Loc; Size=$Size; Appearance="Button"; FlatStyle="Flat"; TextAlign="MiddleCenter"; UseMnemonic=$false
        BackColor=$script:SegTrack; ForeColor=$script:Theme.TextPrimary
    }
    $r.FlatAppearance.BorderSize = 0
    $r.FlatAppearance.CheckedBackColor = $script:SegOn
    $r.Add_CheckedChanged({ $this.Font = if ($this.Checked) { $fontBold } else { $form.Font } })
    return $r
}

# Input field: plain background with a line under it (thicker when focused). The combo box inside is clipped, so
# its system frame and arrow button are not visible (they ignore the dark theme); the arrow is a label.
function New-Field($Ctrl, [int]$Width) {
    $isCombo = ($Ctrl -is [System.Windows.Forms.ComboBox])
    $p = New-Object System.Windows.Forms.Panel -Property @{ Size="$Width,30"; BackColor=$script:FieldBg }
    $clip = New-Object System.Windows.Forms.Panel -Property @{ Location="8,5"; Size="100,20"; BackColor=$script:FieldBg }
    $Ctrl.BackColor = $script:FieldBg; $Ctrl.ForeColor = $script:Theme.TextPrimary
    $Ctrl.Location = if ($isCombo) { "-3,-3" } else { "0,1" }
    if ($isCombo -and $Ctrl.DropDownStyle -eq "DropDown") { $clip.Height = 17; $clip.Top = 6 }   # editable = lower
    $clip.Controls.Add($Ctrl); $p.Controls.Add($clip)
    $arrow = $null
    if ($isCombo) {
        $arrow = New-Object System.Windows.Forms.Label -Property @{ Text=[string][char]0xE70D; Font=New-Object System.Drawing.Font("Segoe MDL2 Assets",7); Size="26,28"; TextAlign="MiddleCenter"; ForeColor=$script:Theme.TextSecondary; BackColor=$script:FieldBg; Tag=$Ctrl }
        $arrow.Add_Click({ $c = $this.Tag; if ($c.Enabled) { [void]$c.Focus(); $c.DroppedDown = $true } })
        $p.Controls.Add($arrow)
    }
    $p.Tag = @{ Clip=$clip; Ctrl=$Ctrl; Arrow=$arrow }
    $p.Add_Resize({ Set-FieldLayout $this })
    $p.Add_Paint({
        param($s, $e)
        $f = $s.ContainsFocus
        $br = New-Object System.Drawing.SolidBrush($(if ($f) { $script:LinkColor } else { $script:FieldLine }))
        $h = if ($f) { 2 } else { 1 }
        $e.Graphics.FillRectangle($br, 0, ($s.Height - $h), $s.Width, $h); $br.Dispose()
    })
    $Ctrl.Add_GotFocus({ $this.Parent.Parent.Invalidate() })
    $Ctrl.Add_LostFocus({ $this.Parent.Parent.Invalidate() })
    Set-FieldLayout $p
    return $p
}
function Set-FieldLayout($P) {
    $t = $P.Tag
    if ($null -eq $t) { return }
    if ($null -ne $t.Arrow) {
        $t.Clip.Width = [Math]::Max(10, $P.Width - 8 - 26)
        $t.Ctrl.Width = $P.Width + 4
        $t.Arrow.Location = New-Object System.Drawing.Point(($P.Width - 26), 0)
        if ($t.Ctrl.DropDownWidth -lt $P.Width) { $t.Ctrl.DropDownWidth = $P.Width }
    } else { $t.Clip.Width = [Math]::Max(10, $P.Width - 14); $t.Ctrl.Width = $t.Clip.Width }
}

# Drop-down with fixed choices. $Prefix = gray words before the chosen value ("then by  Aspect ratio")
$script:ChoiceDraw = {
    param($s, $e)
    if ($e.Index -lt 0) { return }
    $edit = (($e.State -band [System.Windows.Forms.DrawItemState]::ComboBoxEdit) -ne 0)
    $sel  = (($e.State -band [System.Windows.Forms.DrawItemState]::Selected) -ne 0) -and (-not $edit)
    $bg = New-Object System.Drawing.SolidBrush($(if ($sel) { $script:Theme.ButtonHover } else { $s.BackColor })); $e.Graphics.FillRectangle($bg, $e.Bounds); $bg.Dispose()
    $fl = [System.Windows.Forms.TextFormatFlags]"Left,VerticalCenter,NoPrefix,EndEllipsis,NoPadding"
    $r = $e.Bounds; $r.X += $(if ($edit) { 0 } else { 6 }); $r.Width -= 6
    $pre = [string]$s.Tag
    if ($edit -and $pre) {
        [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $pre, $s.Font, $r, $script:Theme.TextSecondary, $fl)
        $w = [System.Windows.Forms.TextRenderer]::MeasureText($e.Graphics, $pre, $s.Font, $r.Size, $fl).Width + 5
        $r.X += $w; $r.Width -= $w
    }
    [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, [string]$s.Items[$e.Index], $s.Font, $r, $script:Theme.TextPrimary, $fl)
}
function New-ChoiceCombo([string]$Prefix) {
    $c = New-Object System.Windows.Forms.ComboBox -Property @{ DropDownStyle="DropDownList"; FlatStyle="Flat"; DrawMode="OwnerDrawFixed"; ItemHeight=20; Tag=$Prefix }
    $c.Add_DrawItem($script:ChoiceDraw)
    return $c
}

# ------------------------------------------------------------------------------
# Left column: settings from top to bottom. Positions and visibility: Set-OptionsLayout
# ------------------------------------------------------------------------------
$LX = 20; $LW = 272
$pnlLeft = New-Object System.Windows.Forms.Panel -Property @{ Dock="Left"; Width=312; BackColor=$script:Theme.WindowBg }
function New-SectionLabel([string]$Key) { return (New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText $Key); Size="230,22"; Font=$fontHead; ForeColor=$script:Theme.TextPrimary }) }

# Photos: editable box with a list of recently used folders (a folder can also be dropped onto the window)
$lblSource = New-SectionLabel "SecPhotos"
$btnScanContent = New-QuietButton ([string][char]0xE72C) "0,0" "30,24" $script:Theme.WindowBg -Icon
$toolTip.SetToolTip($btnScanContent, (Get-LocText "BtnScan"))
$txtSource = New-Object System.Windows.Forms.ComboBox -Property @{ MaxLength=248; DropDownStyle="DropDown"; FlatStyle="Flat"; DropDownWidth=520 }
$fldSource = New-Field $txtSource ($LW - 38)
$toolTip.SetToolTip($txtSource, (Get-LocText "TipSourceDrop"))
$btnBrowseSource = New-QuietButton ([string][char]0xED25) "0,0" "32,30" $script:FieldBg -Icon
$toolTip.SetToolTip($btnBrowseSource, (Get-LocText "BtnBrowse"))
$chkSubfolders = New-Object System.Windows.Forms.CheckBox -Property @{ Text=(Get-LocText "ChkSubfolders"); Size="$LW,22"; ForeColor=$script:Theme.TextPrimary }

# "446 photos, without .gif  Choose types": the check boxes of the file types are in a pop-up
$lnkTypes = New-Object System.Windows.Forms.LinkLabel -Property @{
    Size="$LW,20"; TextAlign="MiddleLeft"; UseMnemonic=$false; AutoEllipsis=$true; LinkBehavior="HoverUnderline"
    ForeColor=$script:Theme.TextSecondary; LinkColor=$script:LinkColor; ActiveLinkColor=$script:LinkColor; LinkArea=(New-Object System.Windows.Forms.LinkArea(0, 0))
}
$flpFileTypes = New-Object System.Windows.Forms.FlowLayoutPanel -Property @{
    FlowDirection="TopDown"; WrapContents=$false; AutoScroll=$true; BackColor=$script:Theme.CardBg; ForeColor=$script:Theme.TextPrimary; Font=$form.Font
}
$typesHost = New-Object System.Windows.Forms.ToolStripControlHost($flpFileTypes)
$typesHost.AutoSize = $false; $typesHost.Margin = New-Object System.Windows.Forms.Padding(0)
$typesPopup = New-Object System.Windows.Forms.ToolStripDropDown -Property @{ BackColor=$script:Theme.CardBg; Padding=(New-Object System.Windows.Forms.Padding(1)) }
[void]$typesPopup.Items.Add($typesHost)
function Show-TypesPopup {
    $sz = New-Object System.Drawing.Size(190, [Math]::Min(330, 12 + 29 * [Math]::Max(1, $flpFileTypes.Controls.Count)))
    $flpFileTypes.MinimumSize = $sz; $flpFileTypes.Size = $sz; $typesHost.Size = $sz
    $typesPopup.Show($lnkTypes, (New-Object System.Drawing.Point(0, $lnkTypes.Height)))
}
$lnkTypes.Add_LinkClicked({ Show-TypesPopup })

# What to do
$lblMode = New-SectionLabel "SecAction"
$pnlOpModeGroup = New-Object System.Windows.Forms.Panel -Property @{ Size="$LW,34"; BackColor=$script:SegTrack }
$rdoCopy       = New-SegmentButton (Get-LocText "RdoCopy") "3,3" "86,28"
$rdoMove       = New-SegmentButton (Get-LocText "RdoMove") "89,3" "86,28"
$rdoRenameOnly = New-SegmentButton (Get-LocText "RdoRenameOnly") "175,3" "94,28"
$rdoCopy.Checked = $true
$pnlOpModeGroup.Controls.AddRange(@($rdoCopy,$rdoMove,$rdoRenameOnly))

# Folder levels: sort by X, then by Y, then Z, then W; date format only when a date is used
$lblSortBy  = New-SectionLabel "LblSortBy"
$cmbSortBy  = New-ChoiceCombo "";                            $fldSortBy  = New-Field $cmbSortBy $LW
$cmbDateFmt = New-ChoiceCombo (Get-LocText "LblDateFmt");    $fldDateFmt = New-Field $cmbDateFmt $LW
$cmbThenBy  = New-ChoiceCombo (Get-LocText "LblThenBy");     $fldThenBy  = New-Field $cmbThenBy $LW
$cmbThenBy3 = New-ChoiceCombo (Get-LocText "LblThenBy");     $fldThenBy3 = New-Field $cmbThenBy3 $LW
$cmbThenBy4 = New-ChoiceCombo (Get-LocText "LblThenBy");     $fldThenBy4 = New-Field $cmbThenBy4 $LW
$toolTip.SetToolTip($cmbDateFmt, (Get-LocText "TipDateFormat"))

# Target. The choice is kept in three (hidden) radio buttons, the drop-down only shows and changes them.
$lblTargetMode = New-SectionLabel "LblTargetMode"
$cmbDest = New-ChoiceCombo ""; $fldDest = New-Field $cmbDest $LW
foreach ($k in @("RdoDestWork","RdoDestEachSub","RdoDestCustom")) { [void]$cmbDest.Items.Add((Get-LocText $k)) }
$pnlTargetModeGroup = New-Object System.Windows.Forms.Panel
$rdoDestWork    = New-Object System.Windows.Forms.RadioButton -Property @{ Checked=$true }
$rdoDestEachSub = New-Object System.Windows.Forms.RadioButton
$rdoDestCustom  = New-Object System.Windows.Forms.RadioButton
$pnlTargetModeGroup.Controls.AddRange(@($rdoDestWork,$rdoDestEachSub,$rdoDestCustom))
$txtTarget = New-Object System.Windows.Forms.TextBox -Property @{ MaxLength=248; BorderStyle="None"; Enabled=$false }
$fldTarget = New-Field $txtTarget ($LW - 38)
$btnBrowseTarget = New-QuietButton ([string][char]0xED25) "0,0" "32,30" $script:FieldBg -Icon; $btnBrowseTarget.Enabled = $false
$toolTip.SetToolTip($btnBrowseTarget, (Get-LocText "BtnBrowse"))
$chkNoSubfolders = New-Object System.Windows.Forms.CheckBox -Property @{ Text=(Get-LocText "ChkNoSubfolders"); Size="$LW,22"; Enabled=$false; ForeColor=$script:Theme.TextPrimary }
$chkPrefixRatio  = New-Object System.Windows.Forms.CheckBox -Property @{ Text=(Get-LocText "ChkPrefixRatio"); Size="$LW,22"; Checked=$true; ForeColor=$script:Theme.TextPrimary }
function Update-PrefixTooltip { $chkPrefixRatio.Text = (Get-LocText "ChkPrefixRatio" (Format-RatioPrefix 1.6)); $toolTip.SetToolTip($chkPrefixRatio, (Get-LocText "ChkPrefixTooltip" (Format-RatioPrefix 1.6))) }
Update-PrefixTooltip

$btnSettings = New-QuietButton ([string][char]0xE713) "14,0" "36,34" $script:Theme.WindowBg -Icon
$btnSettings.Font = New-Object System.Drawing.Font("Segoe MDL2 Assets", 13)
$toolTip.SetToolTip($btnSettings, (Get-LocText "BtnSettings"))
$btnHelp = New-QuietButton ([string][char]0xE897) "54,0" "36,34" $script:Theme.WindowBg -Icon
$btnHelp.Font = $btnSettings.Font
$toolTip.SetToolTip($btnHelp, (Get-LocText "TipHelp"))

$pnlLeft.Controls.AddRange(@($lblSource,$btnScanContent,$fldSource,$btnBrowseSource,$chkSubfolders,$lnkTypes,$lblMode,$pnlOpModeGroup,$lblSortBy,$fldSortBy,$fldDateFmt,$fldThenBy,$fldThenBy3,$fldThenBy4,$lblTargetMode,$fldDest,$fldTarget,$btnBrowseTarget,$chkNoSubfolders,$chkPrefixRatio,$btnSettings,$btnHelp))
$pnlLeft.Add_Resize({ $btnSettings.Top = $pnlLeft.ClientSize.Height - 46; $btnHelp.Top = $btnSettings.Top })

# Everything one under another without the parts that do not apply
function Set-OptionsLayout {
    $ren = $rdoRenameOnly.Checked
    $custom = ((-not $ren) -and $rdoDestCustom.Checked)
    $useDate = ((-not $ren) -and (-not ($custom -and $chkNoSubfolders.Checked)) -and (Test-SortUses "date"))
    $showLv3 = ((-not $ren) -and $script:SortThenBy -ne "none")
    $showLv4 = ($showLv3 -and $script:SortThenBy3 -ne "none")
    # Show, height of the row, controls with their x
    $rows = @(
        @($true, 25, @(@($lblSource,$LX), @($btnScanContent,($LX + $LW - 31)))),
        @($true, 36, @(@($fldSource,$LX), @($btnBrowseSource,($LX + $LW - 32)))),
        @($true, 25, @(,@($chkSubfolders,$LX))),
        @($true, 38, @(,@($lnkTypes,($LX - 3)))),
        @($true, 25, @(,@($lblMode,$LX))),
        @($true, 52, @(,@($pnlOpModeGroup,$LX))),
        @((-not $ren), 25, @(,@($lblSortBy,$LX))),
        @((-not $ren), 36, @(,@($fldSortBy,$LX))),
        @($useDate, 36, @(,@($fldDateFmt,$LX))),
        @((-not $ren), $(if ($showLv3) { 36 } else { 48 }), @(,@($fldThenBy,$LX))),
        @($showLv3, $(if ($showLv4) { 36 } else { 48 }), @(,@($fldThenBy3,$LX))),
        @($showLv4, 48, @(,@($fldThenBy4,$LX))),
        @((-not $ren), 25, @(,@($lblTargetMode,$LX))),
        @((-not $ren), 36, @(,@($fldDest,$LX))),
        @($custom, 36, @(@($fldTarget,$LX), @($btnBrowseTarget,($LX + $LW - 32)))),
        @($custom, 25, @(,@($chkNoSubfolders,$LX))),
        @((-not $ren), 26, @(,@($chkPrefixRatio,$LX)))
    )
    $pnlLeft.SuspendLayout()
    $y = 18
    foreach ($r in $rows) {
        foreach ($c in $r[2]) { $c[0].Visible = $r[0]; if ($r[0]) { $c[0].Location = New-Object System.Drawing.Point($c[1], $y) } }
        if ($r[0]) { $y += $r[1] }
    }
    $pnlLeft.ResumeLayout()
}

# ------------------------------------------------------------------------------
# Right column: the result (folders, or the ratio rules) and the main button
# ------------------------------------------------------------------------------
$pnlRight = New-Object System.Windows.Forms.Panel -Property @{ Dock="Fill"; BackColor=$script:Theme.CardBg; Padding="28,16,28,0" }
$pnlBody  = New-Object System.Windows.Forms.Panel -Property @{ Dock="Fill"; BackColor=$script:Theme.CardBg }

$pnlHead = New-Object System.Windows.Forms.Panel -Property @{ Dock="Top"; Height=62; BackColor=$script:Theme.CardBg }
$lblTitle2 = New-Object System.Windows.Forms.Label -Property @{ Location="-4,0"; Size="400,30"; Font=$fontTitle; AutoEllipsis=$true; UseMnemonic=$false; ForeColor=$script:Theme.TextPrimary }
# Where a real photo from the folder will end up with the current settings
$lblExample = New-Object System.Windows.Forms.Label -Property @{ Location="-2,31"; Size="500,20"; AutoEllipsis=$true; UseMnemonic=$false; ForeColor=$script:Theme.TextSecondary }
# Only when sorting by ratio and something else: switches between the folders and the rules
$btnViewToggle = New-QuietButton "" "0,2" "190,28" $script:Theme.CardBg; $btnViewToggle.TextAlign = "MiddleRight"
$pnlHead.Controls.AddRange(@($lblTitle2,$lblExample,$btnViewToggle))
$pnlHead.Add_Resize({
    $w = $pnlHead.ClientSize.Width
    $btnViewToggle.Left = $w - $btnViewToggle.Width; $lblExample.Width = $w
    $lblTitle2.Width = $w - $(if ($script:ToggleShown) { $btnViewToggle.Width } else { 0 })
})
$script:ToggleShown = $false; $script:ShowRulesView = $false; $script:GapCount = 0; $script:DisabledHits = @{}
$btnViewToggle.Add_Click({ $script:ShowRulesView = (-not $script:ShowRulesView); Set-ResultView; Refresh-FolderUI })

# Column headers: positions are set together with the rows (Set-RuleRowsLayout)
$pnlRuleHead = New-Object System.Windows.Forms.Panel -Property @{ Dock="Top"; Height=22; BackColor=$script:Theme.CardBg }
$script:RuleHeaders = @{}
foreach ($hk in @("ColRule","ColTargetSub","ColCount")) {
    $hl = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText $hk); Size="60,18"; ForeColor=$script:Theme.TextSecondary }
    $script:RuleHeaders[$hk] = $hl; $pnlRuleHead.Controls.Add($hl)
}
$script:RuleHeaders["ColCount"].TextAlign = "TopRight"

$pnlRules = New-Object System.Windows.Forms.Panel -Property @{ Dock="Fill"; AutoScroll=$false; BorderStyle="None"; BackColor=$script:Theme.CardBg }
# Rows always fit the width (Set-RuleRowsLayout): only vertical scrolling
$pnlRules.HorizontalScroll.Maximum = 0
$pnlRules.HorizontalScroll.Visible = $false
$pnlRules.HorizontalScroll.Enabled = $false
$pnlRules.AutoScroll = $true
$btnAddRule = New-QuietButton (Get-LocText "BtnAddRule") "0,0" "210,28" $script:Theme.CardBg   # sits under the last rule
$btnResetRules = New-QuietButton (Get-LocText "BtnResetBuiltinRules") "0,0" "240,28" $script:Theme.CardBg   # sits next to Add rule

# Folder preview: name, bar and number of photos (drawn here; the texts stay in the items for screen readers)
$lvFolders = New-Object System.Windows.Forms.ListView -Property @{
    Dock="Fill"; View="Details"; HeaderStyle="None"; FullRowSelect=$true; MultiSelect=$false; HideSelection=$true; BorderStyle="None"; Visible=$false
    BackColor=$script:Theme.CardBg; ForeColor=$script:Theme.TextPrimary; Font=New-Object System.Drawing.Font("Segoe UI",10); ShowItemToolTips=$true; OwnerDraw=$true
}
$lvFolders.SmallImageList = New-Object System.Windows.Forms.ImageList -Property @{ ImageSize="1,30" }   # row height
[void]$lvFolders.Columns.Add("", 400); [void]$lvFolders.Columns.Add("", 80)
try { [System.Windows.Forms.Control].GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"NonPublic,Instance").SetValue($lvFolders, $true, $null) } catch {}
$script:PreviewMax = 1; $script:PreviewNameW = 100; $script:PreviewCount = $null
function Set-FolderColumns {
    # Room for the vertical scrollbar only when it is needed (otherwise a horizontal one would appear too)
    $n = $lvFolders.Items.Count
    $sb = if ($n -gt 0 -and ($n * $lvFolders.Items[0].Bounds.Height) -gt $lvFolders.Height) { [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth } else { 0 }
    $w = [Math]::Max(200, $lvFolders.Width - $sb - 84)
    if ($lvFolders.Columns[0].Width -ne $w) { $lvFolders.Columns[0].Width = $w }
}
$lvFolders.Add_Resize({ Set-FolderColumns; $lvFolders.Invalidate() })
$lvFolders.Add_DrawSubItem({
    param($s, $e)
    $b = $e.Bounds; $g = $e.Graphics
    $bg = New-Object System.Drawing.SolidBrush($s.BackColor); $g.FillRectangle($bg, $b); $bg.Dispose()
    $fl = [System.Windows.Forms.TextFormatFlags]"VerticalCenter,NoPrefix,EndEllipsis,NoPadding"
    if ($e.ColumnIndex -eq 0) {
        $nameW = [Math]::Min($script:PreviewNameW, [int]($b.Width * 0.6))
        [System.Windows.Forms.TextRenderer]::DrawText($g, $e.Item.Text, $s.Font, (New-Object System.Drawing.Rectangle($b.X, $b.Y, $nameW, $b.Height)), $e.Item.ForeColor, $fl)
        $x = $b.X + $nameW + 24
        $w = [int]([Math]::Max(3, ($b.Right - $x) * [double]$e.Item.Tag / $script:PreviewMax))
        $br = New-Object System.Drawing.SolidBrush($(if ($e.Item.ForeColor -eq $script:Theme.MergedText) { $script:BarWarn } else { $script:BarColor }))
        $g.FillRectangle($br, $x, ($b.Y + [int]($b.Height / 2) - 4), $w, 8); $br.Dispose()
    } else {
        [System.Windows.Forms.TextRenderer]::DrawText($g, [string]$e.Item.Tag, $s.Font, (New-Object System.Drawing.Rectangle($b.X, $b.Y, ($b.Width - 4), $b.Height)), $e.Item.ForeColor, ($fl -bor [System.Windows.Forms.TextFormatFlags]::Right))
    }
})

# Notes under the list (each one only when it has something to say)
$flpNotes = New-Object System.Windows.Forms.FlowLayoutPanel -Property @{
    Dock="Bottom"; AutoSize=$true; AutoSizeMode="GrowAndShrink"; FlowDirection="TopDown"; WrapContents=$false; BackColor=$script:Theme.CardBg; Padding="0,4,0,6"
}
# Photos that will be left out; the links lead to the place where it can be fixed (Update-RuleCounts)
$lblCounts = New-Object System.Windows.Forms.LinkLabel -Property @{
    Size="500,22"; Margin="0,2,0,0"; TextAlign="MiddleLeft"; AutoEllipsis=$true; UseMnemonic=$false; Visible=$false; ForeColor=$script:Theme.WarnBarText
    LinkColor=$lnkTypes.LinkColor; ActiveLinkColor=$lnkTypes.ActiveLinkColor; VisitedLinkColor=$lnkTypes.VisitedLinkColor; LinkBehavior=$lnkTypes.LinkBehavior
}
$lblCounts.Add_LinkClicked({
    param($s, $e)
    if ($script:IsRunning) { return }
    switch ([string]$e.Link.LinkData) {
        "Rules"  { Show-RulesView }
        "Enable" {
            foreach ($i in @($script:DisabledHits.Keys)) { $script:Rules[$i].Active = $true }
            Refresh-FolderUI; Request-DelayedSaveConfig
        }
        "Add"    { $btnAddRule.PerformClick() }
        "Codecs" { [void](Show-CodecsDialog $form @() $false) }
    }
})
function Show-RulesView { $script:ShowRulesView = $true; Set-ResultView; Refresh-FolderUI }
$lblAnomalyBanner = New-Object System.Windows.Forms.Label -Property @{
    Size="500,26"; Margin="0,2,0,2"; TextAlign="MiddleLeft"; Padding="8,0,8,0"; AutoEllipsis=$true
    Font=$fontBold; Cursor="Hand"; Visible=$false; BackColor=$script:Theme.WarnBarBg; ForeColor=$script:Theme.WarnBarText
}
$lblAnomalyBanner.Add_Click({
    if (-not $script:RulesViewShown -and -not $script:IsRunning) { Show-RulesView; return }   # first to the rules, the next click shows the details
    if (-not [string]::IsNullOrWhiteSpace($script:LastAnomaliesText)) {
        [void](Show-AppMessage $script:LastAnomaliesText (Get-LocText "AnomalyDetailTitle") "OK" "Warning")
    }
})
# Merged folders: one colored item per folder that receives photos from 2+ rules (same color as in the table)
$flpMerged = New-Object System.Windows.Forms.FlowLayoutPanel -Property @{ Size="500,22"; Margin="0,2,0,0"; WrapContents=$false; AutoScroll=$false; BackColor=$script:Theme.CardBg; Visible=$false }
$lblFilterStatusBanner = New-Object System.Windows.Forms.Label -Property @{ Size="500,22"; Margin="0,2,0,0"; TextAlign="MiddleLeft"; AutoEllipsis=$true; Visible=$false; ForeColor=$script:Theme.TextSecondary }
$flpNotes.Controls.AddRange(@($lblCounts,$lblAnomalyBanner,$flpMerged,$lblFilterStatusBanner))

$pnlBody.Controls.AddRange(@($pnlRules,$lvFolders,$flpNotes,$pnlRuleHead,$pnlHead))   # docked from the last one; "Fill" gets the rest
$pnlBody.Add_Resize({ foreach ($c in @($lblCounts,$lblAnomalyBanner,$flpMerged,$lblFilterStatusBanner)) { $c.Width = [Math]::Max(300, $pnlBody.ClientSize.Width) } })

# The rules are shown when they are the whole result; with two levels the folders are shown and the rules are one click away.
# When no photo gets through the rules (e.g. none is ticked) the folders would be empty: the rules are shown instead,
# and they stay after the first one is ticked, so the view does not jump away while choosing.
function Set-ResultView {
    $ren = $rdoRenameOnly.Checked
    $rulesUsed = ((-not $ren) -and (Test-SortUses "ratio"))
    $only = ((@(Get-ActiveSortLevels).Count -eq 1 -and $script:SortBy -eq "ratio") -or ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked))
    $noneActive = (@($script:Rules | Where-Object { $_.Active }).Count -eq 0)
    $blocked = ($rulesUsed -and ($noneActive -or ($script:PlanCount -eq 0 -and $script:GapCount -gt 0)))
    if ($blocked -and -not $only) { $script:ShowRulesView = $true }
    $script:ToggleShown = ($rulesUsed -and -not $only -and -not $blocked)
    $showRules = ($rulesUsed -and ($only -or $script:ShowRulesView))
    $btnViewToggle.Visible = $script:ToggleShown
    $btnViewToggle.Text = if ($showRules) { Get-LocText "ShowFolders" } else { Get-LocText "ShowRules" }
    $lblTitle2.Width = $pnlHead.ClientSize.Width - $(if ($script:ToggleShown) { $btnViewToggle.Width } else { 0 })
    $pnlRuleHead.Visible = $showRules; $pnlRules.Visible = $showRules; $lvFolders.Visible = (-not $showRules)
    $script:RulesViewShown = $showRules
    if (-not $showRules) { $lblFilterStatusBanner.Visible = $false; $flpMerged.Visible = $false }
    if (-not $rulesUsed) { $lblAnomalyBanner.Visible = $false }
}

# --- Bottom of the right column: undo and status on the left, the main button on the right ---
$pnlFoot = New-Object System.Windows.Forms.Panel -Property @{ Dock="Bottom"; Height=76; BackColor=$script:Theme.CardBg }
$pnlFoot.Add_Paint({ param($s, $e); $pen = New-Object System.Drawing.Pen($script:Theme.CardBorder, 1); $e.Graphics.DrawLine($pen, 0, 0, $s.Width, 0); $pen.Dispose() })
$btnUndo = New-QuietButton (Get-LocText "BtnUndo") "-5,11" "330,26" $script:Theme.CardBg; $btnUndo.Enabled = $false; $btnUndo.Visible = $false; $btnUndo.AutoEllipsis = $true
$toolTip.SetToolTip($btnUndo, (Get-LocText "TipUndo"))
$lblStatus = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "StatusReady"); Location="-1,40"; Size="330,32"; AutoEllipsis=$true; UseMnemonic=$false; ForeColor=$script:Theme.TextSecondary }
$btnAction = New-Object System.Windows.Forms.Button -Property @{
    Text=(Get-LocText "BtnStartSort"); Location="0,16"; Size="250,44"; FlatStyle="Flat"; AutoEllipsis=$true
    Font=New-Object System.Drawing.Font("Segoe UI",10.5,[System.Drawing.FontStyle]::Bold)
    BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText
}
$btnAction.FlatAppearance.BorderSize = 0
# Windows draws the text of an inactive button in a shade of its background (unreadable in the dark theme): drawn again here
$btnAction.Add_Paint({
    param($s, $e)
    if ($s.Enabled) { return }
    $r = $s.ClientRectangle; $r.Inflate(-3, -3)
    $b = New-Object System.Drawing.SolidBrush($s.BackColor); $e.Graphics.FillRectangle($b, $r); $b.Dispose()
    [System.Windows.Forms.TextRenderer]::DrawText($e.Graphics, $s.Text, $s.Font, $r, $script:Theme.TextSecondary, [System.Windows.Forms.TextFormatFlags]"HorizontalCenter,VerticalCenter,EndEllipsis,NoPrefix")
})
# Inactive = light gray with a border (dark gray text on the dark accent color was unreadable)
$btnAction.Add_EnabledChanged({
    if ($this.Enabled) {
        $this.BackColor = $script:Theme.Accent; $this.ForeColor = $script:Theme.AccentText; $this.FlatAppearance.BorderSize = 0
    } else {
        $this.BackColor = $script:Theme.ButtonBg; $this.FlatAppearance.BorderColor = $script:Theme.ButtonBorder; $this.FlatAppearance.BorderSize = 1
    }
})
$progressBar = New-Object System.Windows.Forms.ProgressBar -Property @{ Location="0,0"; Size="500,4"; Style="Continuous"; Visible=$false }
$pnlFoot.Controls.AddRange(@($progressBar,$btnUndo,$lblStatus,$btnAction))
$pnlFoot.Add_Resize({
    $w = $pnlFoot.ClientSize.Width
    $progressBar.Width = $w; $btnAction.Left = $w - $btnAction.Width
    $btnUndo.Width = $btnAction.Left - 10; $lblStatus.Width = $btnAction.Left - 16
    $pnlFoot.Invalidate()
})

$pnlRight.Controls.AddRange(@($pnlBody,$pnlFoot))
$form.Controls.AddRange(@($pnlRight,$pnlLeft))
$pnlLeft.TabIndex = 0; $pnlRight.TabIndex = 1
Disable-Mnemonics $form

# On small or zoomed screens (e.g. a notebook at 150 %) the window must not be taller than the screen
$waH = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Height
if ($form.Height -gt $waH) { $form.Height = [Math]::Max($form.MinimumSize.Height, $waH) }
