# Photo Ratio Sorter - Main window controls
# Loaded by PhotoRatioSorter.ps1 (dot-sourced, shares its variables). Do not run on its own.

# ==============================================================================
# Main GUI (Windows 11 Fluent Cards + Independent RadioButton Groups)
# ==============================================================================
Initialize-AppIcon
Save-AppState $false

$form = New-Object System.Windows.Forms.Form -Property @{
    Text="$(Get-LocText 'AppTitle')  v$AppVersion"; Size="1000,735"; StartPosition="CenterScreen"; FormBorderStyle="FixedSingle"; MaximizeBox=$false; Font=New-Object System.Drawing.Font("Segoe UI",9)
    BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
}
if ($null -ne $script:WindowIcon) { $form.Icon = $script:WindowIcon }
$script:MainForm = $form
$toolTip = New-Object System.Windows.Forms.ToolTip

Set-DialogDarkTitle $form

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
function Update-PrefixTooltip { $chkPrefixRatio.Text = (Get-LocText "ChkPrefixRatio" (Format-RatioPrefix 1.6)); $toolTip.SetToolTip($chkPrefixRatio, (Get-LocText "ChkPrefixTooltip" (Format-RatioPrefix 1.6))) }
Update-PrefixTooltip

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
        [void](Show-AppMessage $script:LastAnomaliesText (Get-LocText "AnomalyDetailTitle") "OK" "Warning")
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
Disable-Mnemonics $form
