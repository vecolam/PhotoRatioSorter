# Sort My Shots - Main window controls
# Loaded by SortMyShots.ps1 (dot-sourced, shares its variables). Do not run on its own.

# ==============================================================================
# Main window: settings in the left column, the result and the main button in the right one.
# The left column has a fixed width, the right one takes the rest of the window. The presets are tabs in the top bar.
# ==============================================================================
Initialize-AppIcon
Save-AppState $false

$form = New-Object System.Windows.Forms.Form -Property @{
    Text="$(Get-LocText 'AppTitle')  v$AppVersion"; Size="1040,760"; MinimumSize="1000,708"; StartPosition="CenterScreen"
    FormBorderStyle="Sizable"; MaximizeBox=$true; Font=(New-AppFont 9.75)
    BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
}
if ($null -ne $script:WindowIcon) { $form.Icon = $script:WindowIcon }
$script:MainForm = $form
if (Test-Path -LiteralPath $LauncherPath) { [UiTaskbar]::SetWindow($form, $AppUserModelId, $LauncherPath, "Sort My Shots") }
$toolTip = New-Object System.Windows.Forms.ToolTip

Set-DialogDarkTitle $form; Set-TopBarTitle $form

$fontBold  = (New-AppFont 9.75 -Bold)
$fontHead  = New-AppFont 10.5 -Bold
$fontIcon  = New-Object System.Drawing.Font("Segoe MDL2 Assets",10)

# Colors used only by this window
$script:LinkColor = $script:Theme.Link
$script:FieldBg   = $script:Theme.FieldBg
$script:SegTrack  = $script:Theme.FieldBg
$script:BarColor  = $script:Theme.Bar
$script:BarWarn   = $script:Theme.BarWarn

# Text button without a frame. -Icon = a glyph from Segoe MDL2 Assets (part of Windows 10/11)
function New-QuietButton([string]$Text, [string]$Loc, [string]$Size, $Back, [switch]$Icon) {
    $b = New-Object UiButton -Property @{ Text=$Text; Location=$Loc; Size=$Size; FlatStyle="Flat"; BackColor=$Back; ForeColor=$script:LinkColor; Cursor="Hand"; TextAlign="MiddleLeft" }
    $b.FlatAppearance.BorderSize = 0
    $b.FlatAppearance.MouseOverBackColor = $script:Theme.ButtonHover
    if ($Icon) { $b.Font = $fontIcon; $b.TextAlign = "MiddleCenter"; $b.ForeColor = $script:Theme.TextSecondary }
    return $b
}
# One of the choices next to each other; the chosen one is filled
function New-SegmentButton([string]$Text, [string]$Loc, [string]$Size) {
    $r = New-Object UiSegment -Property @{ Text=$Text; Location=$Loc; Size=$Size; UseMnemonic=$false; BackColor=$script:SegTrack; ForeColor=$script:Theme.TextPrimary }
    $r.Add_CheckedChanged({ $this.Font = if ($this.Checked) { $fontBold } else { $form.Font } })
    return $r
}

# Input field: a rounded box, outlined when focused. The combo box inside is clipped, so
# its system frame and arrow button are not visible (they ignore the dark theme); the arrow is a label.
function New-Field($Ctrl, [int]$Width) {
    $isCombo = ($Ctrl -is [System.Windows.Forms.ComboBox])
    $p = New-Object UiField -Property @{ Size="$Width,30"; BackColor=$script:FieldBg }
    $clip = New-Object System.Windows.Forms.Panel -Property @{ Location="10,5"; Size="100,20"; BackColor=$script:FieldBg }
    $Ctrl.BackColor = $script:FieldBg; $Ctrl.ForeColor = $script:Theme.TextPrimary
    $Ctrl.Location = if ($isCombo) { "-3,-3" } else { "0,1" }
    if ($isCombo -and $Ctrl.DropDownStyle -eq "DropDown") { $clip.Height = 17; $clip.Top = 6 }   # editable = lower
    $clip.Controls.Add($Ctrl); $p.Controls.Add($clip)
    $arrow = $null
    if ($isCombo) {
        $arrow = New-Object UiLabel -Property @{ Text=[string][char]0xE70D; Font=New-Object System.Drawing.Font("Segoe MDL2 Assets",7); Size="24,24"; TextAlign="MiddleCenter"; ForeColor=$script:Theme.TextSecondary; BackColor=$script:FieldBg; Tag=$Ctrl }
        $arrow.Add_Click({ $c = $this.Tag; if ($c.Enabled) { [void]$c.Focus(); $c.DroppedDown = $true } })
        $p.Controls.Add($arrow)
    }
    $p.Tag = @{ Clip=$clip; Ctrl=$Ctrl; Arrow=$arrow }
    $p.Add_Resize({ Set-FieldLayout $this })
    $Ctrl.Add_GotFocus({ $this.Parent.Parent.Invalidate() })
    $Ctrl.Add_LostFocus({ $this.Parent.Parent.Invalidate() })
    Set-FieldLayout $p
    return $p
}
function Set-FieldLayout($P) {
    $t = $P.Tag
    if ($null -eq $t) { return }
    if ($null -ne $t.Arrow) {
        $t.Clip.Width = [Math]::Max(10, $P.Width - 10 - 28)
        $t.Ctrl.Width = $P.Width + 4
        $t.Arrow.Location = New-Object System.Drawing.Point(($P.Width - 28), 3)
        if ($t.Ctrl.DropDownWidth -lt $P.Width) { $t.Ctrl.DropDownWidth = $P.Width }
    } else { $t.Clip.Width = [Math]::Max(10, $P.Width - 20); $t.Ctrl.Width = $t.Clip.Width }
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
        [UiText]::DrawText($e.Graphics, $pre, $s.Font, $r, $script:Theme.TextSecondary, $fl)
        $w = [UiText]::MeasureText($e.Graphics, $pre, $s.Font, $r.Size, $fl).Width + 5
        $r.X += $w; $r.Width -= $w
    }
    [UiText]::DrawText($e.Graphics, [string]$s.Items[$e.Index], $s.Font, $r, $script:Theme.TextPrimary, $fl)
}
function New-ChoiceCombo([string]$Prefix) {
    $c = New-Object UiCombo -Property @{ DropDownStyle="DropDownList"; FlatStyle="Flat"; DrawMode="OwnerDrawFixed"; ItemHeight=20; Tag=$Prefix }
    $c.Add_DrawItem($script:ChoiceDraw)
    return $c
}

# ------------------------------------------------------------------------------
# Left column: settings from top to bottom. Positions and visibility: Set-OptionsLayout
# ------------------------------------------------------------------------------
$LX = 20; $LW = 272
$pnlLeft = New-Object System.Windows.Forms.Panel -Property @{ Dock="Left"; Width=312; BackColor=$script:Theme.WindowBg }
function New-SectionLabel([string]$Key) { return (New-Object UiLabel -Property @{ Text=(Get-LocText $Key); Size="230,22"; Font=$fontHead; ForeColor=$script:Theme.TextPrimary }) }

# Photos: editable box with a list of recently used folders (a folder can also be dropped onto the window)
$lblSource = New-SectionLabel "SecPhotos"
$btnScanContent = New-QuietButton ([string][char]0xE72C) "0,0" "30,24" $script:Theme.WindowBg -Icon
$toolTip.SetToolTip($btnScanContent, (Get-LocText "BtnScan"))
$txtSource = New-Object UiCombo -Property @{ MaxLength=248; DropDownStyle="DropDown"; FlatStyle="Flat"; DropDownWidth=520 }
$txtSource.Font = $script:InputFont
$fldSource = New-Field $txtSource ($LW - 38)
$toolTip.SetToolTip($txtSource, (Get-LocText "TipSourceDrop"))
$btnBrowseSource = New-QuietButton ([string][char]0xED25) "0,0" "32,30" $script:FieldBg -Icon
$toolTip.SetToolTip($btnBrowseSource, (Get-LocText "BtnBrowse"))
$chkSubfolders = New-Object UiCheck -Property @{ Text=(Get-LocText "ChkSubfolders"); Size="$LW,22"; ForeColor=$script:Theme.TextPrimary }

# "446 photos, without .gif  Choose types": the check boxes of the file types are in a pop-up
$lnkTypes = New-Object UiLink -Property @{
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

# Menu of the presets and the list of those that do not fit (same kind of pop-up)
$flpPreset = New-Object System.Windows.Forms.FlowLayoutPanel -Property @{ FlowDirection="TopDown"; WrapContents=$false; BackColor=$script:Theme.CardBg; Font=$form.Font; Padding="5,5,5,5" }
$presetHost = New-Object System.Windows.Forms.ToolStripControlHost($flpPreset)
$presetHost.AutoSize = $false; $presetHost.Margin = New-Object System.Windows.Forms.Padding(0)
$presetPopup = New-Object System.Windows.Forms.ToolStripDropDown -Property @{ BackColor=$script:Theme.CardBg; Padding=(New-Object System.Windows.Forms.Padding(1)) }
[void]$presetPopup.Items.Add($presetHost)
# $Items = @(tag, text) pairs; $OnClick gets the button as $this
function Show-ButtonMenu($Items, $Under, [scriptblock]$OnClick) {
    while ($flpPreset.Controls.Count -gt 0) { $o = $flpPreset.Controls[0]; $flpPreset.Controls.RemoveAt(0); $o.Dispose() }
    $w = 200; foreach ($i in $Items) { $w = [Math]::Max($w, [UiText]::MeasureText($i[1], $form.Font).Width + 24) }
    $w = [Math]::Min($w, 420); $h = 32 * @($Items).Count; $maxH = [Math]::Max(200, $form.ClientSize.Height - 120)
    $scroll = ($h -gt $maxH); $flpPreset.AutoScroll = $scroll
    foreach ($i in $Items) {
        $b = New-QuietButton $i[1] "0,0" "$w,32" $script:Theme.CardBg; $b.ForeColor = $script:Theme.TextPrimary; $b.Tag = $i[0]; $b.Margin = New-Object System.Windows.Forms.Padding(0)
        $b.Add_Click($OnClick); $flpPreset.Controls.Add($b)
    }
    $sz = New-Object System.Drawing.Size(($w + 10 + $(if ($scroll) { 20 } else { 0 })), ([Math]::Min($h, $maxH) + 10))
    $flpPreset.MinimumSize = $sz; $flpPreset.MaximumSize = $sz; $flpPreset.Size = $sz; $presetHost.Size = $sz
    $presetPopup.Show($Under, (New-Object System.Drawing.Point([Math]::Min(0, ($Under.Width - $(if ($Under.Right -gt $form.ClientSize.Width - $sz.Width) { $sz.Width } else { 0 }))), ($Under.Height + 4))))
}

# ------------------------------------------------------------------------------
# Top bar with the presets. Which tabs fit: Set-PresetTabs
# ------------------------------------------------------------------------------
$pnlTop = New-Object System.Windows.Forms.Panel -Property @{ Dock="Top"; Height=58; BackColor=$script:Theme.TopBar }
$fontTab = New-AppFont 11.25; $fontTabOn = New-AppFont 11.25 -Bold
function New-TabButton([string]$Text, [bool]$On) {
    $b = New-Object UiButton -Property @{ Text=$Text; UseMnemonic=$false; Radius=9; Height=36; Font=$(if ($On) { $fontTabOn } else { $fontTab }) }
    $b.BackColor = if ($On) { $script:Theme.TabBg } else { $script:Theme.TopBar }; $b.ForeColor = if ($On) { $script:Theme.TabText } else { $script:Theme.TopText }
    $b.FlatAppearance.MouseOverBackColor = if ($On) { $script:Theme.TabBg } else { $script:Theme.TopHover }
    return $b
}
function Get-TabWidth([string]$Text) { return ([UiText]::MeasureText($Text, $fontTabOn, (New-Object System.Drawing.Size(9999, 40)), [System.Windows.Forms.TextFormatFlags]"NoPadding,NoPrefix").Width + 28) }
$btnMorePresets = New-TabButton "" $false; $btnMorePresets.BackColor = $script:Theme.TopHover; $btnMorePresets.Glyph = [string][char]0xE70D; $btnMorePresets.GlyphFont = New-Object System.Drawing.Font("Segoe MDL2 Assets", 7.5)
$btnMorePresets.FlatAppearance.MouseOverBackColor = [UiStyle]::Mix($script:Theme.TopHover, $script:Theme.TopText, 0.12)
$btnPreset = New-TabButton ([string][char]0xE712) $false; $btnPreset.Font = New-Object System.Drawing.Font("Segoe MDL2 Assets", 11); $btnPreset.Width = 44
$toolTip.SetToolTip($btnPreset, (Get-LocText "TipPresetMenu"))
$pnlTop.Controls.AddRange(@($btnMorePresets, $btnPreset))

# What to do
$lblMode = New-SectionLabel "SecAction"
$pnlOpModeGroup = New-Object UiField -Property @{ FocusLine=$false; Size="$LW,34"; BackColor=$script:SegTrack }
$rdoCopy       = New-SegmentButton (Get-LocText "RdoCopy") "3,3" "86,28"
$rdoMove       = New-SegmentButton (Get-LocText "RdoMove") "89,3" "86,28"
$rdoRenameOnly = New-SegmentButton (Get-LocText "RdoRenameOnly") "175,3" "94,28"
$rdoCopy.Checked = $true
$pnlOpModeGroup.Controls.AddRange(@($rdoCopy,$rdoMove,$rdoRenameOnly))

# Folder levels: sort by X, then by Y, then Z, then W; date format only when a date is used
$lblSortBy  = New-SectionLabel "SecFolders"
$cmbSortBy  = New-ChoiceCombo (Get-LocText "LblSortBy");     $fldSortBy  = New-Field $cmbSortBy $LW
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
$txtTarget = New-Object System.Windows.Forms.TextBox -Property @{ MaxLength=248; BorderStyle="None"; Enabled=$false; Font=$script:InputFont }
$fldTarget = New-Field $txtTarget ($LW - 38)
$btnBrowseTarget = New-QuietButton ([string][char]0xED25) "0,0" "32,30" $script:FieldBg -Icon; $btnBrowseTarget.Enabled = $false
$toolTip.SetToolTip($btnBrowseTarget, (Get-LocText "BtnBrowse"))
$chkNoSubfolders = New-Object UiCheck -Property @{ Text=(Get-LocText "ChkNoSubfolders"); Size="$LW,22"; Enabled=$false; ForeColor=$script:Theme.TextPrimary }
$chkPrefixRatio  = New-Object UiCheck -Property @{ Text=(Get-LocText "ChkPrefixRatio"); Size="$LW,22"; Checked=$true; ForeColor=$script:Theme.TextPrimary }
function Update-PrefixTooltip { $chkPrefixRatio.Text = (Get-LocText "ChkPrefixRatio" (Format-RatioPrefix 1.6)); $toolTip.SetToolTip($chkPrefixRatio, (Get-LocText "ChkPrefixTooltip" (Format-RatioPrefix 1.6))) }
Update-PrefixTooltip

$btnSettings = New-QuietButton ([string][char]0xE713) "14,0" "36,34" $script:Theme.WindowBg -Icon
$btnSettings.Font = New-Object System.Drawing.Font("Segoe MDL2 Assets", 13)
$toolTip.SetToolTip($btnSettings, (Get-LocText "BtnSettings"))
$btnHelp = New-QuietButton ([string][char]0xE897) "54,0" "36,34" $script:Theme.WindowBg -Icon
$btnHelp.Font = $btnSettings.Font
$toolTip.SetToolTip($btnHelp, (Get-LocText "TipHelp"))

$pnlLeft.Controls.AddRange(@($lblSource,$btnScanContent,$fldSource,$btnBrowseSource,$chkSubfolders,$lnkTypes,$lblMode,$pnlOpModeGroup,$lblSortBy,$fldSortBy,$fldDateFmt,$fldThenBy,$fldThenBy3,$fldThenBy4,$lblTargetMode,$fldDest,$fldTarget,$btnBrowseTarget,$chkNoSubfolders,$chkPrefixRatio,$btnSettings,$btnHelp))
$pnlLeft.Add_Resize({ $btnSettings.Top = $pnlLeft.ClientSize.Height - 46; $btnHelp.Top = $btnSettings.Top; if ($script:ConfigLoaded) { Set-OptionsLayout } })

# Everything one under another without the parts that do not apply
function Set-OptionsLayout {
    $ren = $rdoRenameOnly.Checked
    $custom = ((-not $ren) -and $rdoDestCustom.Checked)
    $useDate = ((-not $ren) -and (-not ($custom -and $chkNoSubfolders.Checked)) -and (Test-SortUses "date"))
    $showLv3 = ((-not $ren) -and $script:SortThenBy -ne "none")
    $showLv4 = ($showLv3 -and $script:SortThenBy3 -ne "none")
    # With every option shown in the smallest window the rows move closer together
    $tight = if ($showLv4 -and $useDate -and $custom -and $pnlLeft.ClientSize.Height -lt 640) { 1 } else { 0 }
    $f = 36 - 2 * $tight; $e = 48 - 5 * $tight
    # Show, height of the row, controls with their x
    $rows = @(
        @($true, 25, @(@($lblSource,($LX - 2)), @($btnScanContent,($LX + $LW - 31)))),
        @($true, $f, @(@($fldSource,$LX), @($btnBrowseSource,($LX + $LW - 32)))),
        @($true, 25, @(,@($chkSubfolders,$LX))),
        @($true, $(38 - 4 * $tight), @(,@($lnkTypes,($LX - 3)))),
        @($true, 25, @(,@($lblMode,($LX - 2)))),
        @($true, $(52 - 4 * $tight), @(,@($pnlOpModeGroup,$LX))),
        @((-not $ren), 25, @(,@($lblSortBy,($LX - 2)))),
        @((-not $ren), $f, @(,@($fldSortBy,$LX))),
        @($useDate, $f, @(,@($fldDateFmt,$LX))),
        @((-not $ren), $(if ($showLv3) { $f } else { $e }), @(,@($fldThenBy,$LX))),
        @($showLv3, $(if ($showLv4) { $f } else { $e }), @(,@($fldThenBy3,$LX))),
        @($showLv4, $e, @(,@($fldThenBy4,$LX))),
        @((-not $ren), 25, @(,@($lblTargetMode,($LX - 2)))),
        @((-not $ren), $f, @(,@($fldDest,$LX))),
        @($custom, $f, @(@($fldTarget,$LX), @($btnBrowseTarget,($LX + $LW - 32)))),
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
$pnlRight = New-Object System.Windows.Forms.Panel -Property @{ Dock="Fill"; BackColor=$script:Theme.CardBg; Padding="28,18,28,0" }
$pnlBody  = New-Object System.Windows.Forms.Panel -Property @{ Dock="Fill"; BackColor=$script:Theme.CardBg }

$pnlHead = New-Object System.Windows.Forms.Panel -Property @{ Dock="Top"; Height=114; BackColor=$script:Theme.CardBg }
$lblTitle2 = New-Object UiLabel -Property @{ Location="-6,0"; Size="400,50"; TextAlign="MiddleLeft"; Font=(New-AppFont 27 -Display); AutoEllipsis=$true; UseMnemonic=$false; ForeColor=$script:Theme.TextPrimary }
# The whole task as a sentence; the underlined words open the setting in the left column (Update-TaskText)
$lblTask = New-Object UiLink -Property @{
    Location="-3,54"; Size="500,46"; Font=(New-AppFont 10.5); UseMnemonic=$false; LinkBehavior="HoverUnderline"
    ForeColor=$script:Theme.TextSecondary; LinkColor=$script:LinkColor; ActiveLinkColor=$script:LinkColor; LinkArea=(New-Object System.Windows.Forms.LinkArea(0, 0))
}
# Where a real photo from the folder will end up with the current settings
$lblExample = New-Object UiLabel -Property @{ Location="-4,83"; Size="500,22"; Font=(New-AppFont 10.5); AutoEllipsis=$true; UseMnemonic=$false; ForeColor=$script:Theme.TextSecondary }
# Only when sorting by ratio and something else: switches between the folders and the rules
$btnViewToggle = New-QuietButton "" "0,12" "190,28" $script:Theme.CardBg; $btnViewToggle.TextAlign = "MiddleRight"
# Only for a long list of folders: opens or closes all groups
$btnExpand = New-QuietButton "" "0,0" "130,26" $script:Theme.CardBg; $btnExpand.TextAlign = "MiddleRight"; $btnExpand.Visible = $false
$pnlHead.Controls.AddRange(@($lblTitle2,$lblTask,$lblExample,$btnViewToggle,$btnExpand))
$script:ToggleShown = $false; $script:ExpandShown = $false; $script:ShowRulesView = $false; $script:GapCount = 0; $script:DisabledHits = @{}
# The head is as high as the sentence needs (one to three lines); a long headline gets a smaller font
function Set-HeadLayout {
    $w = $pnlHead.ClientSize.Width
    $btnViewToggle.Left = $w - $btnViewToggle.Width; $lblTask.Width = $w + 3
    $lblTitle2.Width = $w + 4 - $(if ($script:ToggleShown) { $btnViewToggle.Width } else { 0 })
    foreach ($s in 27, 20, 16) {
        $lblTitle2.Font = New-AppFont $s -Display
        if ([UiText]::MeasureText($lblTitle2.Text, $lblTitle2.Font).Width -le $lblTitle2.Width) { break }
    }
    $h = 54 + $(if ($lblTask.Text) { $lblTask.GetPreferredSize((New-Object System.Drawing.Size($lblTask.Width, 0))).Height } else { 0 })
    $lblTask.Height = [Math]::Max(1, $h - 54); $lblExample.Top = $h + 1
    $btnExpand.Location = New-Object System.Drawing.Point(($w - $btnExpand.Width), ($h - 1))
    $lblExample.Width = $w - $(if ($script:ExpandShown) { $btnExpand.Width } else { 0 })
    if ($pnlHead.Height -ne $h + 36) { $pnlHead.Height = $h + 36 }
}
$pnlHead.Add_Resize({ Set-HeadLayout })
$btnViewToggle.Add_Click({ $script:ShowRulesView = (-not $script:ShowRulesView); Set-ResultView; Refresh-FolderUI })

# A very fine division (hundreds of folders with a single file): offers months instead of days, or years
$pnlNotice = New-Object System.Windows.Forms.Panel -Property @{ Dock="Top"; Height=46; BackColor=$script:Theme.CardBg; Visible=$false }
$fldNotice = New-Object UiField -Property @{ Location="0,0"; Size="500,38"; BackColor=$script:Theme.WindowBg }
$lblNotice = New-Object UiLink -Property @{
    Location="10,1"; Size="480,36"; TextAlign="MiddleLeft"; AutoEllipsis=$true; UseMnemonic=$false; LinkBehavior="HoverUnderline"; BackColor=$script:Theme.WindowBg
    ForeColor=$script:Theme.TextPrimary; LinkColor=$script:LinkColor; ActiveLinkColor=$script:LinkColor
}
$fldNotice.Controls.Add($lblNotice); $pnlNotice.Controls.Add($fldNotice)
$pnlNotice.Add_Resize({ $fldNotice.Width = $pnlNotice.ClientSize.Width; $lblNotice.Width = $fldNotice.Width - 20 })

$pnlRules = New-Object System.Windows.Forms.Panel -Property @{ Dock="Fill"; AutoScroll=$false; BorderStyle="None"; BackColor=$script:Theme.CardBg }
# Rows always fit the width (Set-RuleRowsLayout): only vertical scrolling
$pnlRules.HorizontalScroll.Maximum = 0
$pnlRules.HorizontalScroll.Visible = $false
$pnlRules.HorizontalScroll.Enabled = $false
$pnlRules.AutoScroll = $true
Set-ScrollTheme $pnlRules
$btnAddRule = New-QuietButton (Get-LocText "BtnAddRule") "0,0" "210,28" $script:Theme.CardBg   # sits under the last rule
$btnResetRules = New-QuietButton (Get-LocText "BtnResetBuiltinRules") "0,0" "240,28" $script:Theme.CardBg   # sits next to Add rule

# Folder preview: name, bar and number of photos (drawn here; the texts stay in the items for screen readers).
# Tag of an item: @{ Kind="row"|"group"; Label; Small; SmallWarn; Count; Warn; Child; Open; Key }  (Show-FolderRows)
$lvFolders = New-Object System.Windows.Forms.ListView -Property @{
    Dock="Fill"; View="Details"; HeaderStyle="None"; FullRowSelect=$true; MultiSelect=$false; HideSelection=$true; BorderStyle="None"; Visible=$false
    BackColor=$script:Theme.CardBg; ForeColor=$script:Theme.TextPrimary; Font=(New-AppFont 10.5); ShowItemToolTips=$true; OwnerDraw=$true
}
$fontGroup = New-AppFont 11.25 -Bold; $fontSmall = New-AppFont 9.75; $fontChevron = New-Object System.Drawing.Font("Segoe MDL2 Assets", 7.5)
$lvFolders.SmallImageList = New-Object System.Windows.Forms.ImageList -Property @{ ImageSize="1,32" }   # row height
[void]$lvFolders.Columns.Add("", 400); [void]$lvFolders.Columns.Add("", 80)
Set-ScrollTheme $lvFolders
try { [System.Windows.Forms.Control].GetProperty("DoubleBuffered", [System.Reflection.BindingFlags]"NonPublic,Instance").SetValue($lvFolders, $true, $null) } catch {}
$script:PreviewMax = 1; $script:PreviewNameW = 100; $script:PreviewCount = $null
function Set-FolderColumns {
    # Room for the vertical scrollbar only when it is needed (otherwise a horizontal one would appear too)
    $n = $lvFolders.Items.Count
    $sb = if ($n -gt 0 -and ($n * $lvFolders.Items[0].Bounds.Height) -gt $lvFolders.Height) { [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth } else { 0 }
    $w = [Math]::Max(200, $lvFolders.Width - $sb - 84)
    if ($lvFolders.Columns[0].Width -ne $w) { $lvFolders.Columns[0].Width = $w }
    if ($lvFolders.IsHandleCreated) { [Win32Dwm]::HideHorizontalBar($lvFolders.Handle) }
}
$lvFolders.Add_Resize({ Set-FolderColumns; $lvFolders.Invalidate() })
$lvFolders.Add_DrawSubItem({
    param($s, $e)
    $b = $e.Bounds; $g = $e.Graphics; $t = $e.Item.Tag; $isGroup = ($t.Kind -eq "group")
    $back = if ($e.Item.Selected -and $s.Focused) { $script:Theme.ButtonHover } else { $s.BackColor }   # visible for the keyboard
    $bg = New-Object System.Drawing.SolidBrush($back); $g.FillRectangle($bg, $b); $bg.Dispose()
    $fl = [System.Windows.Forms.TextFormatFlags]"VerticalCenter,NoPrefix,EndEllipsis,NoPadding,SingleLine"
    $col = if ($t.Warn) { $script:Theme.MergedText } else { $script:Theme.TextPrimary }
    if ($isGroup) { $pen = New-Object System.Drawing.Pen($script:Theme.CardBorder, 1); $g.DrawLine($pen, $b.X, ($b.Bottom - 1), $b.Right, ($b.Bottom - 1)); $pen.Dispose() }
    if ($e.ColumnIndex -eq 1) {
        $f = if ($isGroup) { $fontGroup } else { $s.Font }
        [UiText]::DrawText($g, (Format-Count $t.Count), $f, (New-Object System.Drawing.Rectangle($b.X, $b.Y, ($b.Width - 4), $b.Height)), $col, ($fl -bor [System.Windows.Forms.TextFormatFlags]::Right))
        return
    }
    $x = $b.X
    if ($isGroup) {
        [UiText]::DrawText($g, [string][char]$(if ($t.Open) { 0xE70D } else { 0xE76C }), $fontChevron, (New-Object System.Drawing.Rectangle($x, $b.Y, 14, $b.Height)), $script:Theme.TextSecondary, $fl)
        $x += 22
        $nw = [Math]::Min([int]($b.Width * 0.6), [UiText]::MeasureText($g, $t.Label, $fontGroup, $b.Size, $fl).Width)
        [UiText]::DrawText($g, $t.Label, $fontGroup, (New-Object System.Drawing.Rectangle($x, $b.Y, $nw, $b.Height)), $col, $fl)
        $x += $nw + 12
        [UiText]::DrawText($g, $t.Small, $fontSmall, (New-Object System.Drawing.Rectangle($x, ($b.Y + 1), ($b.Right - $x), $b.Height)), $script:Theme.TextSecondary, $fl)
        if ($t.SmallWarn) {
            $x += [UiText]::MeasureText($g, $t.Small, $fontSmall, $b.Size, $fl).Width + 10
            [UiText]::DrawText($g, $t.SmallWarn, $fontSmall, (New-Object System.Drawing.Rectangle($x, ($b.Y + 1), ($b.Right - $x), $b.Height)), $script:Theme.MergedText, $fl)
        }
        return
    }
    if ($t.Child) { $x += 22 }
    $nameW = [Math]::Min($script:PreviewNameW, [int]($b.Width * 0.6))
    [UiText]::DrawText($g, $t.Label, $s.Font, (New-Object System.Drawing.Rectangle($x, $b.Y, $nameW, $b.Height)), $col, $fl)
    $x += $nameW + 24
    $w = [Math]::Max(4, ($b.Right - $x) * [double]$t.Count / $script:PreviewMax)
    [UiStyle]::Round($g, $(if ($t.Warn) { $script:BarWarn } else { $script:BarColor }), (New-Object System.Drawing.RectangleF($x, ($b.Y + [int]($b.Height / 2) - 6), $w, 12)), 3)
})

# Notes under the list (each one only when it has something to say)
$flpNotes = New-Object System.Windows.Forms.FlowLayoutPanel -Property @{
    Dock="Bottom"; AutoSize=$true; AutoSizeMode="GrowAndShrink"; FlowDirection="TopDown"; WrapContents=$false; BackColor=$script:Theme.CardBg; Padding="0,4,0,6"
}
# Photos that will be left out; the links lead to the place where it can be fixed (Update-RuleCounts)
$lblCounts = New-Object UiLink -Property @{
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
$lblAnomalyBanner = New-Object UiLabel -Property @{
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
$lblFilterStatusBanner = New-Object UiLabel -Property @{ Size="500,22"; Margin="0,2,0,0"; TextAlign="MiddleLeft"; AutoEllipsis=$true; Visible=$false; ForeColor=$script:Theme.TextSecondary }
$flpNotes.Controls.AddRange(@($lblCounts,$lblAnomalyBanner,$flpMerged,$lblFilterStatusBanner))

$pnlBody.Controls.AddRange(@($pnlRules,$lvFolders,$flpNotes,$pnlNotice,$pnlHead))   # docked from the last one; "Fill" gets the rest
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
    Set-HeadLayout
    $pnlRules.Visible = $showRules; $lvFolders.Visible = (-not $showRules)
    $script:RulesViewShown = $showRules
    if (-not $showRules) { $lblFilterStatusBanner.Visible = $false; $flpMerged.Visible = $false }
    if ($showRules) { $pnlNotice.Visible = $false; $script:ExpandShown = $false; $btnExpand.Visible = $false }
    if (-not $rulesUsed) { $lblAnomalyBanner.Visible = $false }
}

# --- Bottom of the right column: undo and status on the left, the main button on the right ---
$pnlFoot = New-Object System.Windows.Forms.Panel -Property @{ Dock="Bottom"; Height=84; BackColor=$script:Theme.CardBg }
$pnlFoot.Add_Paint({ param($s, $e); $pen = New-Object System.Drawing.Pen($script:Theme.CardBorder, 1); $e.Graphics.DrawLine($pen, 0, 0, $s.Width, 0); $pen.Dispose() })
$btnUndo = New-QuietButton (Get-LocText "BtnUndo") "-7,14" "330,26" $script:Theme.CardBg; $btnUndo.Enabled = $false; $btnUndo.Visible = $false; $btnUndo.AutoEllipsis = $true
$toolTip.SetToolTip($btnUndo, (Get-LocText "TipUndo"))
$lblStatus = New-Object UiLabel -Property @{ Text=(Get-LocText "StatusReady"); Location="-3,42"; Size="330,34"; AutoEllipsis=$true; UseMnemonic=$false; ForeColor=$script:Theme.TextSecondary }
$btnAction = New-Object UiButton -Property @{
    Text=(Get-LocText "BtnStartSort"); Location="0,17"; Size="260,50"; AutoEllipsis=$true; Radius=9; Font=(New-AppFont 12.75 -Bold)
    BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText
}
$btnAction.FlatAppearance.BorderSize = 0; $btnAction.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
# Inactive = quiet with a border
$btnAction.Add_EnabledChanged({
    $this.BackColor = if ($this.Enabled) { $script:Theme.Accent } else { $script:Theme.ButtonBg }
    $this.FlatAppearance.BorderSize = if ($this.Enabled) { 0 } else { 1 }
})
# As wide as its text needs (long translations, large counts)
function Set-ActionWidth {
    $btnAction.Width = [Math]::Min(420, [Math]::Max(220, [UiText]::MeasureText($btnAction.Text, $btnAction.Font).Width + 48))
    $w = $pnlFoot.ClientSize.Width; $btnAction.Left = $w - $btnAction.Width; $btnUndo.Width = $btnAction.Left - 10; $lblStatus.Width = $btnAction.Left - 16
}
$btnAction.Add_TextChanged({ Set-ActionWidth })
$progressBar = New-Object UiProgress -Property @{ Location="0,0"; Size="500,4"; Visible=$false; ForeColor=$script:Theme.Shape; BackColor=$script:Theme.CardBorder }
$pnlFoot.Controls.AddRange(@($progressBar,$btnUndo,$lblStatus,$btnAction))
$pnlFoot.Add_Resize({
    $progressBar.Width = $pnlFoot.ClientSize.Width; Set-ActionWidth
    $pnlFoot.Invalidate()
})

$pnlRight.Controls.AddRange(@($pnlBody,$pnlFoot))
$form.Controls.AddRange(@($pnlRight,$pnlLeft,$pnlTop))
$pnlTop.TabIndex = 0; $pnlLeft.TabIndex = 1; $pnlRight.TabIndex = 2
Disable-Mnemonics $form

# On small or zoomed screens (e.g. a notebook at 150 %) the window must not be taller than the screen
$waH = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Height
if ($form.Height -gt $waH) { $form.Height = [Math]::Max($form.MinimumSize.Height, $waH) }
