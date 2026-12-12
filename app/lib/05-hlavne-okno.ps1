# Photo Ratio Sorter - Main window controls
# Loaded by PhotoRatioSorter.ps1 (dot-sourced, shares its variables). Do not run on its own.

# ==============================================================================
# Main GUI (Windows 11 Fluent Cards). The window can be resized: section 1 stretches in width,
# the rules table takes all the remaining height.
# ==============================================================================
Initialize-AppIcon
Save-AppState $false

$form = New-Object System.Windows.Forms.Form -Property @{
    Text="$(Get-LocText 'AppTitle')  v$AppVersion"; Size="1000,735"; MinimumSize="1000,650"; StartPosition="CenterScreen"
    FormBorderStyle="Sizable"; MaximizeBox=$true; Font=New-Object System.Drawing.Font("Segoe UI",9)
    BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
}
if ($null -ne $script:WindowIcon) { $form.Icon = $script:WindowIcon }
$script:MainForm = $form
$toolTip = New-Object System.Windows.Forms.ToolTip

Set-DialogDarkTitle $form

function New-FlatButton([string]$Text, [string]$Loc, [string]$Size) {
    $b = New-Object System.Windows.Forms.Button -Property @{ Text=$Text; Location=$Loc; Size=$Size; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $b.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    return $b
}
$cardPaint = {
    param($s, $e)
    $pen = New-Object System.Drawing.Pen($script:Theme.CardBorder, 1)
    $e.Graphics.DrawRectangle($pen, 0, 0, ($s.Width - 1), ($s.Height - 1))
    $pen.Dispose()
}
$anchorLR  = [System.Windows.Forms.AnchorStyles]"Top,Left,Right"
$anchorTR  = [System.Windows.Forms.AnchorStyles]"Top,Right"

# --- Card 1: folders, target mode, operation, file types ---
$pnlCard1 = New-Object System.Windows.Forms.Panel -Property @{ Location="15,8"; Size="955,186"; BackColor=$script:Theme.CardBg; Anchor=$anchorLR }
$pnlCard1.Add_Paint($cardPaint)
$pnlCard1.Add_Resize({ $this.Invalidate() })

$lblTitle1 = New-Object System.Windows.Forms.Label -Property @{
    Text=(Get-LocText "Card1Title"); Location="15,8"; Size="600,20"
    Font=New-Object System.Drawing.Font("Segoe UI",9.5,[System.Drawing.FontStyle]::Bold); ForeColor=$script:Theme.TextPrimary
}

# Working folder: editable box with a list of recently used folders (a folder can also be dropped onto the window)
$lblSource = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "LblSource"); Location="15,35"; Size="130,22"; ForeColor=$script:Theme.TextPrimary }
$txtSource = New-Object System.Windows.Forms.ComboBox -Property @{
    Location="150,32"; Size="400,24"; MaxLength=248; DropDownStyle="DropDown"; FlatStyle="Flat"; DropDownWidth=620; Anchor=$anchorLR
    BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary
}
$btnBrowseSource = New-FlatButton (Get-LocText "BtnBrowse") "556,31" "110,26"; $btnBrowseSource.Anchor = $anchorTR
$btnScanContent  = New-FlatButton (Get-LocText "BtnScan") "672,31" "105,26"; $btnScanContent.Anchor = $anchorTR
$chkSubfolders = New-Object System.Windows.Forms.CheckBox -Property @{ Text=(Get-LocText "ChkSubfolders"); Location="787,33"; Size="160,22"; ForeColor=$script:Theme.TextPrimary; Anchor=$anchorTR }
$toolTip.SetToolTip($txtSource, (Get-LocText "TipSourceDrop"))

# 3 radio buttons for target mode in their own panel (independent of Operation Mode)
$lblTargetMode = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "LblTargetMode"); Location="15,63"; Size="130,22"; ForeColor=$script:Theme.TextPrimary; Font=New-Object System.Drawing.Font("Segoe UI",9,[System.Drawing.FontStyle]::Bold) }
$pnlTargetModeGroup = New-Object System.Windows.Forms.Panel -Property @{ Location="150,59"; Size="620,26"; BackColor=$script:Theme.CardBg }
$rdoDestWork    = New-Object System.Windows.Forms.RadioButton -Property @{ Text=(Get-LocText "RdoDestWork"); Location="0,2"; Size="175,22"; Checked=$true; ForeColor=$script:Theme.TextPrimary }
$rdoDestEachSub = New-Object System.Windows.Forms.RadioButton -Property @{ Text=(Get-LocText "RdoDestEachSub"); Location="180,2"; Size="215,22"; ForeColor=$script:Theme.TextPrimary }
$rdoDestCustom  = New-Object System.Windows.Forms.RadioButton -Property @{ Text=(Get-LocText "RdoDestCustom"); Location="400,2"; Size="215,22"; ForeColor=$script:Theme.TextPrimary }
$pnlTargetModeGroup.Controls.AddRange(@($rdoDestWork,$rdoDestEachSub,$rdoDestCustom))

$lblTarget = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "LblTarget"); Location="15,90"; Size="130,22"; ForeColor=$script:Theme.TextSecondary }
$txtTarget = New-Object System.Windows.Forms.TextBox -Property @{ Location="150,88"; Size="400,24"; MaxLength=248; Enabled=$false; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary; Anchor=$anchorLR }
$btnBrowseTarget = New-FlatButton (Get-LocText "BtnBrowse") "556,87" "110,26"; $btnBrowseTarget.Enabled = $false; $btnBrowseTarget.Anchor = $anchorTR
$chkNoSubfolders = New-Object System.Windows.Forms.CheckBox -Property @{
    Text=(Get-LocText "ChkNoSubfolders"); Location="676,89"; Size="270,22"; Enabled=$false; ForeColor=$script:Theme.TextPrimary; Anchor=$anchorTR
}

# 3 radio buttons for operation mode + aspect ratio prefix checkbox
$lblMode = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "LblMode"); Location="15,120"; Size="130,22"; Font=New-Object System.Drawing.Font("Segoe UI",9,[System.Drawing.FontStyle]::Bold); ForeColor=$script:Theme.TextPrimary }
$pnlOpModeGroup = New-Object System.Windows.Forms.Panel -Property @{ Location="150,116"; Size="545,28"; BackColor=$script:Theme.CardBg }
$rdoCopy       = New-Object System.Windows.Forms.RadioButton -Property @{ Text=(Get-LocText "RdoCopy"); Location="0,2"; Size="180,24"; Checked=$true; ForeColor=$script:Theme.TextPrimary }
$rdoMove       = New-Object System.Windows.Forms.RadioButton -Property @{ Text=(Get-LocText "RdoMove"); Location="184,2"; Size="148,24"; ForeColor=$script:Theme.TextPrimary }
$rdoRenameOnly = New-Object System.Windows.Forms.RadioButton -Property @{ Text=(Get-LocText "RdoRenameOnly"); Location="336,2"; Size="205,24"; ForeColor=$script:Theme.TextPrimary }
$pnlOpModeGroup.Controls.AddRange(@($rdoCopy,$rdoMove,$rdoRenameOnly))

$chkPrefixRatio = New-Object System.Windows.Forms.CheckBox -Property @{ Text=(Get-LocText "ChkPrefixRatio"); Location="700,118"; Size="245,24"; Checked=$true; ForeColor=$script:Theme.TextPrimary; Anchor=$anchorTR }
function Update-PrefixTooltip { $chkPrefixRatio.Text = (Get-LocText "ChkPrefixRatio" (Format-RatioPrefix 1.6)); $toolTip.SetToolTip($chkPrefixRatio, (Get-LocText "ChkPrefixTooltip" (Format-RatioPrefix 1.6))) }
Update-PrefixTooltip

# File types found: one line, scrolls sideways when there are many types
$lblTypes = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "LblTypes"); Location="15,153"; Size="130,22"; ForeColor=$script:Theme.TextPrimary }
$flpFileTypes = New-Object System.Windows.Forms.FlowLayoutPanel -Property @{
    Location="150,149"; Size="795,30"; AutoScroll=$true; WrapContents=$false; BorderStyle="FixedSingle"; Anchor=$anchorLR
    BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary
}

$pnlCard1.Controls.AddRange(@($lblTitle1,$lblSource,$txtSource,$btnBrowseSource,$btnScanContent,$chkSubfolders,$lblTargetMode,$pnlTargetModeGroup,$lblTarget,$txtTarget,$btnBrowseTarget,$chkNoSubfolders,$lblMode,$pnlOpModeGroup,$chkPrefixRatio,$lblTypes,$flpFileTypes))
$form.Controls.Add($pnlCard1)

# --- Card 2: rules table (fills the height) + summary lines under it ---
$pnlCard2 = New-Object System.Windows.Forms.Panel -Property @{
    Location="15,200"; Size="955,382"; BackColor=$script:Theme.CardBg; Padding="10,0,10,8"
    Anchor=[System.Windows.Forms.AnchorStyles]"Top,Bottom,Left,Right"
}
$pnlCard2.Add_Paint($cardPaint)
$pnlCard2.Add_Resize({ $this.Invalidate() })

$pnlCard2Head = New-Object System.Windows.Forms.Panel -Property @{ Dock="Top"; Height=48; BackColor=$script:Theme.CardBg }
$lblTitle2 = New-Object System.Windows.Forms.Label -Property @{
    Text=(Get-LocText "Card2Title"); Location="5,8"; Size="600,20"
    Font=New-Object System.Drawing.Font("Segoe UI",9.5,[System.Drawing.FontStyle]::Bold); ForeColor=$script:Theme.TextPrimary
}
$pnlCard2Head.Controls.Add($lblTitle2)
# Column headers: positions are set together with the rows (Set-RuleRowsLayout)
$script:RuleHeaders = @{}
foreach ($hk in @("ColActive","ColRule","ColTargetSub","ColCount","ColAction")) {
    $hl = New-Object System.Windows.Forms.Label -Property @{
        Text=(Get-LocText $hk); Location="0,29"; Size="60,18"
        Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold); ForeColor=$script:Theme.TextSecondary
    }
    $script:RuleHeaders[$hk] = $hl
    $pnlCard2Head.Controls.Add($hl)
}

$pnlRules = New-Object System.Windows.Forms.Panel -Property @{ Dock="Fill"; AutoScroll=$false; BorderStyle="FixedSingle"; BackColor=$script:Theme.InnerBg }
# Rows always fit the width (Set-RuleRowsLayout): only vertical scrolling
$pnlRules.HorizontalScroll.Maximum = 0
$pnlRules.HorizontalScroll.Visible = $false
$pnlRules.HorizontalScroll.Enabled = $false
$pnlRules.AutoScroll = $true

# Lines under the table (each one only when it has something to say)
$flpCard2Foot = New-Object System.Windows.Forms.FlowLayoutPanel -Property @{
    Dock="Bottom"; AutoSize=$true; AutoSizeMode="GrowAndShrink"; FlowDirection="TopDown"; WrapContents=$false; BackColor=$script:Theme.CardBg; Padding="0,6,0,0"
}
$pnlAddRow = New-Object System.Windows.Forms.Panel -Property @{ Size="900,32"; Margin="0,0,0,2"; BackColor=$script:Theme.CardBg }
$btnAddRule = New-FlatButton (Get-LocText "BtnAddRule") "0,2" "240,28"
$lblCounts = New-Object System.Windows.Forms.Label -Property @{
    Location="252,2"; Size="640,28"; TextAlign="MiddleLeft"; AutoEllipsis=$true; ForeColor=$script:Theme.TextPrimary
    Font=New-Object System.Drawing.Font("Segoe UI",9)
}
$pnlAddRow.Controls.AddRange(@($btnAddRule,$lblCounts))

$lblAnomalyBanner = New-Object System.Windows.Forms.Label -Property @{
    Size="900,22"; Margin="0,2,0,2"; TextAlign="MiddleLeft"; Padding="8,0,8,0"; BorderStyle="FixedSingle"; AutoEllipsis=$true
    Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold); Cursor="Hand"; Visible=$false
    BackColor=$script:Theme.WarnBarBg; ForeColor=$script:Theme.WarnBarText
}
$lblAnomalyBanner.Add_Click({
    if (-not [string]::IsNullOrWhiteSpace($script:LastAnomaliesText)) {
        [void](Show-AppMessage $script:LastAnomaliesText (Get-LocText "AnomalyDetailTitle") "OK" "Warning")
    }
})

# Merged folders: one colored item per folder that receives photos from 2+ rules (same color as in the table)
$flpMerged = New-Object System.Windows.Forms.FlowLayoutPanel -Property @{
    Size="900,22"; Margin="0,2,0,0"; WrapContents=$false; AutoScroll=$false; BackColor=$script:Theme.CardBg; Visible=$false
}

$lblFilterStatusBanner = New-Object System.Windows.Forms.Label -Property @{
    Size="900,22"; Margin="0,2,0,0"; TextAlign="MiddleLeft"; Padding="0,0,8,0"; BorderStyle="None"; AutoEllipsis=$true
    Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold)
    BackColor=$script:Theme.CardBg; ForeColor=$script:Theme.FilterBarText
}
$flpCard2Foot.Controls.AddRange(@($pnlAddRow,$lblAnomalyBanner,$flpMerged,$lblFilterStatusBanner))

$pnlCard2.Controls.AddRange(@($pnlCard2Head,$flpCard2Foot,$pnlRules))
$pnlRules.BringToFront()   # docked "Fill" must be first in z-order to get the space left by Top/Bottom
$form.Controls.Add($pnlCard2)

# Widths of the lines under the table follow the card width
function Set-Card2FootWidths {
    $w = [Math]::Max(300, $pnlCard2.ClientSize.Width - 20)
    foreach ($c in @($pnlAddRow,$lblAnomalyBanner,$flpMerged,$lblFilterStatusBanner)) { $c.Width = $w }
    $lblCounts.Width = [Math]::Max(100, $w - 252)
}
$pnlCard2.Add_Resize({ Set-Card2FootWidths })

# --- Bottom Bar ---
$anchorBL = [System.Windows.Forms.AnchorStyles]"Bottom,Left"
$anchorBR = [System.Windows.Forms.AnchorStyles]"Bottom,Right"
# Settings = gear icon (Segoe MDL2 Assets, part of Windows 10/11), the name is in the tooltip
$btnSettings = New-FlatButton ([string][char]0xE713) "15,590" "52,38"; $btnSettings.Anchor = $anchorBL
$btnSettings.Font = New-Object System.Drawing.Font("Segoe MDL2 Assets", 13)
$toolTip.SetToolTip($btnSettings, (Get-LocText "BtnSettings"))
$btnUndo = New-FlatButton (Get-LocText "BtnUndo") "75,590" "367,38"; $btnUndo.Anchor = $anchorBL; $btnUndo.Enabled = $false; $btnUndo.AutoEllipsis = $true
$toolTip.SetToolTip($btnUndo, (Get-LocText "TipUndo"))

$btnAction = New-Object System.Windows.Forms.Button -Property @{
    Text=(Get-LocText "BtnStartSort"); Location="595,590"; Size="315,38"; FlatStyle="Flat"; Anchor=$anchorBR; AutoEllipsis=$true
    Font=New-Object System.Drawing.Font("Segoe UI",10,[System.Drawing.FontStyle]::Bold)
    BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText
}
$btnAction.FlatAppearance.BorderSize = 0
# Inactive = light gray with a border (dark gray text on the dark accent color was unreadable)
$btnAction.Add_EnabledChanged({
    if ($this.Enabled) {
        $this.BackColor = $script:Theme.Accent; $this.ForeColor = $script:Theme.AccentText; $this.FlatAppearance.BorderSize = 0
    } else {
        $this.BackColor = $script:Theme.ButtonBg; $this.FlatAppearance.BorderColor = $script:Theme.ButtonBorder; $this.FlatAppearance.BorderSize = 1
    }
})

$btnHelp = New-FlatButton "?" "918,590" "52,38"; $btnHelp.Anchor = $anchorBR
$btnHelp.Font = New-Object System.Drawing.Font("Segoe UI",11,[System.Drawing.FontStyle]::Bold)
$toolTip.SetToolTip($btnHelp, (Get-LocText "TipHelp"))

$progressBar = New-Object System.Windows.Forms.ProgressBar -Property @{ Location="15,638"; Size="955,16"; Style="Continuous"; Anchor=[System.Windows.Forms.AnchorStyles]"Bottom,Left,Right" }
$lblStatus = New-Object System.Windows.Forms.Label -Property @{
    Text=(Get-LocText "StatusReady"); Location="15,659"; Size="955,22"; AutoEllipsis=$true; Anchor=[System.Windows.Forms.AnchorStyles]"Bottom,Left,Right"
    ForeColor=$script:Theme.TextSecondary
}

$form.Controls.AddRange(@($btnSettings,$btnUndo,$btnAction,$btnHelp,$progressBar,$lblStatus))
Disable-Mnemonics $form
Set-Card2FootWidths

# On small or zoomed screens (e.g. a notebook at 150 %) the window must not be taller than the screen
$waH = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea.Height
if ($form.Height -gt $waH) { $form.Height = [Math]::Max($form.MinimumSize.Height, $waH) }
