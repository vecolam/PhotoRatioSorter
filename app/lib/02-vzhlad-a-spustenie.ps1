# Photo Ratio Sorter - Colors (light/dark), themed message dialog, single-instance check
# Loaded by PhotoRatioSorter.ps1 (dot-sourced, shares its variables). Do not run on its own.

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
$script:MainForm = $null

function Set-DialogDarkTitle($Dlg) {
    try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($Dlg.Handle, 20, [ref]$useDark, 4) } catch {}
}

# Themed replacement for MessageBox (same look as the rest of the app, dark mode included).
# Buttons: "OK" or "YesNo". Icon: "Information", "Warning", "Error", "Question". Returns a DialogResult.
function Show-AppMessage {
    param([string]$Text, [string]$Title = "", [string]$Buttons = "OK", [string]$Icon = "Information", $Owner = $null)
    if ($null -eq $Owner) { $Owner = [System.Windows.Forms.Form]::ActiveForm }
    if ($null -eq $Owner -and $null -ne $script:MainForm -and $script:MainForm.Visible) { $Owner = $script:MainForm }

    $font = New-Object System.Drawing.Font("Segoe UI", 9)
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=$Title; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; ShowInTaskbar=($null -eq $Owner)
        StartPosition=$(if ($null -ne $Owner) { "CenterParent" } else { "CenterScreen" }); Font=$font; KeyPreview=$true
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    if ($null -ne $script:WindowIcon) { $dlg.Icon = $script:WindowIcon } else { $dlg.ShowIcon = $false }
    Set-DialogDarkTitle $dlg

    $glyph = switch ($Icon) { "Warning" { [char]0xE7BA } "Error" { [char]0xEA39 } "Question" { [char]0xE9CE } default { [char]0xE946 } }
    $glyphColor = switch ($Icon) {
        "Warning" { if ($script:Theme.IsDark) { [System.Drawing.Color]::FromArgb(251, 146, 60) } else { [System.Drawing.Color]::FromArgb(234, 88, 12) } }
        "Error"   { [System.Drawing.Color]::FromArgb(239, 68, 68) }
        default   { $script:Theme.Accent }
    }
    $lblIcon = New-Object System.Windows.Forms.Label -Property @{
        Text=[string]$glyph; Location="18,18"; Size="40,40"; TextAlign="MiddleCenter"
        Font=New-Object System.Drawing.Font("Segoe MDL2 Assets", 22); ForeColor=$glyphColor
    }

    $maxTextW = 470; $maxTextH = 400
    $flags = [System.Windows.Forms.TextFormatFlags]::WordBreak
    $sz = [System.Windows.Forms.TextRenderer]::MeasureText($Text, $font, (New-Object System.Drawing.Size($maxTextW, 0)), $flags)
    $textW = [Math]::Max(220, [Math]::Min($maxTextW, $sz.Width + 6))
    if ($sz.Height -gt $maxTextH) {
        $textW = $maxTextW; $textH = $maxTextH
        $body = New-Object System.Windows.Forms.TextBox -Property @{
            Multiline=$true; ReadOnly=$true; ScrollBars="Vertical"; TabStop=$false; BorderStyle="None"
            BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary; Text=($Text -replace "(?<!`r)`n", "`r`n")
        }
    } else {
        $textH = [Math]::Max(40, $sz.Height + 4)
        $body = New-Object System.Windows.Forms.Label -Property @{ Text=$Text; ForeColor=$script:Theme.TextPrimary; UseMnemonic=$false }
        if ($textH -le 40) { $body.TextAlign = "MiddleLeft" }
    }
    $body.Location = New-Object System.Drawing.Point(70, 18)
    $body.Size = New-Object System.Drawing.Size($textW, $textH)

    $clientW = 70 + $textW + 22
    $btnY = 18 + $textH + 18
    # @(...) keeps a one-button list an array (PowerShell would unroll it to a single hashtable)
    $btnDefs = @(if ($Buttons -eq "YesNo") {
        @(@{ T=(Get-LocText "BtnYes"); R="Yes"; Main=$true }, @{ T=(Get-LocText "BtnNo"); R="No"; Main=$false })
    } else {
        @(@{ T=(Get-LocText "BtnOK"); R="OK"; Main=$true })
    })
    $btnW = 100; $x = $clientW - 22 - ($btnDefs.Count * ($btnW + 8)) + 8
    $mainBtn = $null; $cancelBtn = $null
    foreach ($bd in $btnDefs) {
        $b = New-Object System.Windows.Forms.Button -Property @{ Text=$bd.T; Location="$x,$btnY"; Size="$btnW,32"; FlatStyle="Flat"; DialogResult=$bd.R }
        if ($bd.Main) {
            $b.BackColor = $script:Theme.Accent; $b.ForeColor = $script:Theme.AccentText; $b.FlatAppearance.BorderSize = 0; $mainBtn = $b
        } else {
            $b.BackColor = $script:Theme.ButtonBg; $b.ForeColor = $script:Theme.TextPrimary; $b.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        }
        $cancelBtn = $b
        $dlg.Controls.Add($b); $x += $btnW + 8
    }
    $dlg.Controls.AddRange(@($lblIcon, $body))
    $dlg.AcceptButton = $mainBtn; $dlg.CancelButton = $cancelBtn
    $dlg.ClientSize = New-Object System.Drawing.Size($clientW, ($btnY + 32 + 16))
    # Ctrl+C copies the message, like the system MessageBox
    $dlg.Add_KeyDown({ param($s, $e); if ($e.Control -and $e.KeyCode -eq "C") { try { [System.Windows.Forms.Clipboard]::SetText($Text) } catch {} } })
    $dlg.Add_Shown({ $dlg.ActiveControl = $mainBtn })

    $res = if ($null -ne $Owner) { $dlg.ShowDialog($Owner) } else { $dlg.ShowDialog() }
    $dlg.Dispose()
    return $res
}

if ($script:AvailableLanguages.Count -eq 0) {
    [void](Show-AppMessage "Language files are missing (app\lang\*.json). Please restore the 'app' folder next to the script." "Photo Ratio Sorter" "OK" "Error")
    # "exit" here would only leave this part file (it is dot-sourced) - the main script checks the flag
    $script:QuitApp = $true; return
}

# Single instance: a named mutex is instant and reliable (no slow process scan)
$script:InstanceMutex = New-Object System.Threading.Mutex($false, "Local\PhotoRatioSorter_SingleInstance")
$script:OwnsInstanceMutex = $false
try { $script:OwnsInstanceMutex = $script:InstanceMutex.WaitOne(0) } catch { $script:OwnsInstanceMutex = $true }  # abandoned mutex = previous run crashed
if (-not $script:OwnsInstanceMutex) {
    $otherPid = "?"; $isOtherRunning = $false
    if (Test-Path -LiteralPath $IpcStatePath) {
        try {
            $st = (Get-Content -LiteralPath $IpcStatePath -Raw -Encoding UTF8) | ConvertFrom-Json
            if ($null -ne $st) { $otherPid = $st.Pid; $isOtherRunning = [bool]$st.IsRunning }
        } catch {}
    }
    if ($isOtherRunning) {
        [void](Show-AppMessage (Get-LocText "AlreadyRunningSortingMsg" $otherPid) (Get-LocText "AlreadyRunningSortingTitle") "OK" "Information")
    } else {
        # Hand the folder (or just "come to front") over to the open window and quit quietly
        $cleanInit = ""
        if (-not [string]::IsNullOrWhiteSpace($InitialFolder)) {
            $cleanInit = $InitialFolder.Trim().Trim('"')
            if ($cleanInit -match '^[A-Za-z]:$') { $cleanInit += '\' }
        }
        try { [System.IO.File]::WriteAllText($IpcReqPath, $cleanInit, (New-Object System.Text.UTF8Encoding $false)) } catch {}
    }
    $script:QuitApp = $true; return
}
