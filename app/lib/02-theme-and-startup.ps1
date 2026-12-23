# Sort My Shots - Colors (light/dark), themed message dialog, single-instance check
# Loaded by SortMyShots.ps1 (dot-sourced, shares its variables). Do not run on its own.

# ==============================================================================
# Fonts: Segoe UI, headlines in the font bundled in app\fonts (only for this process, nothing is installed; without the file also Segoe UI)
# ==============================================================================
$script:FontFamilies = @{}
$script:FontCache = @{}
try {
    $script:FontFiles = New-Object System.Drawing.Text.PrivateFontCollection
    foreach ($ff in @(Get-ChildItem -LiteralPath $FontDir -Filter "*.ttf" -File -ErrorAction Stop)) {
        [void][Win32Dwm]::AddFontResourceEx($ff.FullName, 0x10, [IntPtr]::Zero)   # for GDI
        $script:FontFiles.AddFontFile($ff.FullName)                               # for the Font objects
    }
    foreach ($fam in $script:FontFiles.Families) { $script:FontFamilies[$fam.Name] = $fam }
} catch {}
# -Display = the headline font
function New-AppFont([single]$Size, [switch]$Bold, [switch]$Italic, [switch]$Display) {
    $key = "$Size|$Bold|$Italic|$Display"
    if (-not $script:FontCache.ContainsKey($key)) {
        $style = if ($Italic) { [System.Drawing.FontStyle]::Italic } else { [System.Drawing.FontStyle]::Regular }
        $fam = if ($Bold -or $Display) { "Segoe UI Semibold" } else { "Segoe UI" }
        if ($Display -and $null -ne $script:FontFamilies["Bricolage Grotesque"]) { $fam = $script:FontFamilies["Bricolage Grotesque"]; $style = $style -bor [System.Drawing.FontStyle]::Bold }
        $script:FontCache[$key] = New-Object System.Drawing.Font($fam, $Size, $style)
    }
    return $script:FontCache[$key]
}

$script:InputFont = New-AppFont 9.75

# ==============================================================================
# Colors for the light and dark Windows theme
# ==============================================================================
function Get-SystemThemeAndColors {
    $isDark = $false
    try {
        $regPersonalize = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize"
        $val = (Get-ItemProperty -Path $regPersonalize -Name "AppsUseLightTheme" -ErrorAction SilentlyContinue).AppsUseLightTheme
        if ($null -ne $val -and [int]$val -eq 0) { $isDark = $true }
    } catch {}

    if ($isDark) {
        return @{
            IsDark          = $true
            WindowBg        = [System.Drawing.Color]::FromArgb(35, 44, 41)
            CardBg          = [System.Drawing.Color]::FromArgb(27, 34, 32)
            CardBorder      = [System.Drawing.Color]::FromArgb(48, 59, 55)
            InnerBg         = [System.Drawing.Color]::FromArgb(27, 34, 32)
            InnerBorder     = [System.Drawing.Color]::FromArgb(48, 59, 55)
            TextPrimary     = [System.Drawing.Color]::FromArgb(232, 239, 236)
            TextSecondary   = [System.Drawing.Color]::FromArgb(157, 176, 169)
            ButtonBg        = [System.Drawing.Color]::FromArgb(48, 59, 55)
            ButtonHover     = [System.Drawing.Color]::FromArgb(59, 72, 67)
            ButtonBorder    = [System.Drawing.Color]::FromArgb(69, 83, 78)
            Link            = [System.Drawing.Color]::FromArgb(147, 201, 183)
            Accent          = [System.Drawing.Color]::FromArgb(243, 193, 27)
            AccentText      = [System.Drawing.Color]::FromArgb(22, 48, 42)
            TopBar          = [System.Drawing.Color]::FromArgb(20, 56, 47)
            TopText         = [System.Drawing.Color]::FromArgb(207, 227, 220)
            TopHover        = [System.Drawing.Color]::FromArgb(31, 76, 64)
            TabBg           = [System.Drawing.Color]::FromArgb(232, 239, 236)
            TabText         = [System.Drawing.Color]::FromArgb(19, 33, 29)
            FieldBg         = [System.Drawing.Color]::FromArgb(48, 59, 55)
            SegOn           = [System.Drawing.Color]::FromArgb(127, 176, 159)
            SegOnText       = [System.Drawing.Color]::FromArgb(19, 33, 29)
            Bar             = [System.Drawing.Color]::FromArgb(95, 149, 133)
            BarWarn         = [System.Drawing.Color]::FromArgb(201, 138, 60)
            Shape           = [System.Drawing.Color]::FromArgb(127, 176, 159)
            FilterBarBg     = [System.Drawing.Color]::Transparent
            FilterBarText   = [System.Drawing.Color]::FromArgb(147, 201, 183)
            FilterBarBorder = [System.Drawing.Color]::Transparent
            WarnBarBg       = [System.Drawing.Color]::FromArgb(58, 47, 28)
            WarnBarText     = [System.Drawing.Color]::FromArgb(229, 171, 98)
            WarnBarBorder   = [System.Drawing.Color]::FromArgb(92, 74, 42)
            MergedText      = [System.Drawing.Color]::FromArgb(229, 171, 98)
            ErrorText       = [System.Drawing.Color]::FromArgb(240, 133, 124)
            DangerBg        = [System.Drawing.Color]::FromArgb(185, 58, 50)
            DangerText      = [System.Drawing.Color]::FromArgb(255, 255, 255)
        }
    } else {
        return @{
            IsDark          = $false
            WindowBg        = [System.Drawing.Color]::FromArgb(233, 239, 235)
            CardBg          = [System.Drawing.Color]::FromArgb(251, 252, 251)
            CardBorder      = [System.Drawing.Color]::FromArgb(223, 231, 226)
            InnerBg         = [System.Drawing.Color]::FromArgb(251, 252, 251)
            InnerBorder     = [System.Drawing.Color]::FromArgb(207, 218, 211)
            TextPrimary     = [System.Drawing.Color]::FromArgb(22, 48, 42)
            TextSecondary   = [System.Drawing.Color]::FromArgb(93, 113, 107)
            ButtonBg        = [System.Drawing.Color]::FromArgb(251, 252, 251)
            ButtonHover     = [System.Drawing.Color]::FromArgb(223, 231, 226)
            ButtonBorder    = [System.Drawing.Color]::FromArgb(195, 208, 201)
            Link            = [System.Drawing.Color]::FromArgb(29, 90, 74)
            Accent          = [System.Drawing.Color]::FromArgb(243, 193, 27)
            AccentText      = [System.Drawing.Color]::FromArgb(22, 48, 42)
            TopBar          = [System.Drawing.Color]::FromArgb(29, 90, 74)
            TopText         = [System.Drawing.Color]::FromArgb(207, 227, 220)
            TopHover        = [System.Drawing.Color]::FromArgb(43, 107, 89)
            TabBg           = [System.Drawing.Color]::FromArgb(251, 252, 251)
            TabText         = [System.Drawing.Color]::FromArgb(22, 48, 42)
            FieldBg         = [System.Drawing.Color]::FromArgb(251, 252, 251)
            SegOn           = [System.Drawing.Color]::FromArgb(29, 90, 74)
            SegOnText       = [System.Drawing.Color]::FromArgb(255, 255, 255)
            Bar             = [System.Drawing.Color]::FromArgb(127, 176, 159)
            BarWarn         = [System.Drawing.Color]::FromArgb(224, 160, 74)
            Shape           = [System.Drawing.Color]::FromArgb(47, 122, 101)
            FilterBarBg     = [System.Drawing.Color]::Transparent
            FilterBarText   = [System.Drawing.Color]::FromArgb(29, 90, 74)
            FilterBarBorder = [System.Drawing.Color]::Transparent
            WarnBarBg       = [System.Drawing.Color]::FromArgb(251, 239, 217)
            WarnBarText     = [System.Drawing.Color]::FromArgb(138, 82, 8)
            WarnBarBorder   = [System.Drawing.Color]::FromArgb(236, 211, 168)
            MergedText      = [System.Drawing.Color]::FromArgb(148, 89, 10)
            ErrorText       = [System.Drawing.Color]::FromArgb(179, 54, 44)
            DangerBg        = [System.Drawing.Color]::FromArgb(179, 54, 44)
            DangerText      = [System.Drawing.Color]::FromArgb(255, 255, 255)
        }
    }
}

$script:Theme = Get-SystemThemeAndColors
$script:MainForm = $null
[UiStyle]::Focus = $script:Theme.Link; [UiStyle]::On = $script:Theme.SegOn; [UiStyle]::OnText = $script:Theme.SegOnText
[UiStyle]::Line = $script:Theme.TextSecondary; [UiStyle]::Soft = $script:Theme.TextSecondary; [UiStyle]::Field = $script:Theme.FieldBg; [UiStyle]::Dot = $script:Theme.Accent

function Set-DialogDarkTitle($Dlg) {
    try { $useDark = if ($script:Theme.IsDark) { 1 } else { 0 }; [void][Win32Dwm]::DwmSetWindowAttribute($Dlg.Handle, 20, [ref]$useDark, 4) } catch {}
}

# The dialogs were laid out for a smaller font: everything in them grows with it when they open
function Set-DialogStyle($Dlg) {
    Set-DialogDarkTitle $Dlg
    $Dlg.Add_Load({
        $w = $this.Width; $h = $this.Height
        $this.Scale((New-Object System.Drawing.SizeF(1.1, 1.08)))
        $this.Location = New-Object System.Drawing.Point(($this.Left - [int](($this.Width - $w) / 2)), ($this.Top - [int](($this.Height - $h) / 2)))
        Set-InputStyle $this
    })
}
# Fields that Windows draws itself: its own font (always smooth), in the dark theme no white frame and scrollbar
function Set-InputStyle($Parent) {
    foreach ($c in $Parent.Controls) {
        if ($c -is [System.Windows.Forms.TextBoxBase] -or $c -is [System.Windows.Forms.ComboBox]) { $c.Font = $script:InputFont }
        elseif ($c.Controls.Count -gt 0) { Set-InputStyle $c }
        if (-not $script:Theme.IsDark) { continue }
        if ($c -is [System.Windows.Forms.TextBoxBase]) {
            if ($c.BorderStyle -eq "Fixed3D") { $c.BorderStyle = "FixedSingle" }
            [Win32Dwm]::Theme($c.Handle, "DarkMode_Explorer")
        }
        elseif ($c -is [System.Windows.Forms.ComboBox]) { $c.FlatStyle = "Standard"; [Win32Dwm]::Theme($c.Handle, "DarkMode_CFD") }
    }
}
# Title bar in the color of the top bar (Windows 11; older versions ignore it)
function Set-TopBarTitle($Dlg) {
    if ($Dlg.Tag -ne "topbar") { $Dlg.Tag = "topbar"; $Dlg.Add_HandleCreated({ Set-TopBarTitle $this }) }
    try {
        $c = $script:Theme.TopBar; $v = $c.R + 256 * $c.G + 65536 * $c.B; [void][Win32Dwm]::DwmSetWindowAttribute($Dlg.Handle, 35, [ref]$v, 4)
        $c = $script:Theme.TopText; $v = $c.R + 256 * $c.G + 65536 * $c.B; [void][Win32Dwm]::DwmSetWindowAttribute($Dlg.Handle, 36, [ref]$v, 4)
    } catch {}
}
# Scrollbars of a list or a panel follow the dark theme
function Set-ScrollTheme($Ctrl) {
    if (-not $script:Theme.IsDark) { return }
    if ($Ctrl.IsHandleCreated) { [Win32Dwm]::Theme($Ctrl.Handle, "DarkMode_Explorer") }
    $Ctrl.Add_HandleCreated({ try { [Win32Dwm]::Theme($this.Handle, "DarkMode_Explorer") } catch {} })
}

# Themed replacement for MessageBox (same look as the rest of the app, dark mode included).
# Buttons: "OK" or "YesNo". Icon: "Information", "Warning", "Error", "Question". Returns a DialogResult.
function Show-AppMessage {
    param([string]$Text, [string]$Title = "", [string]$Buttons = "OK", [string]$Icon = "Information", $Owner = $null)
    if ($null -eq $Owner) { $Owner = [System.Windows.Forms.Form]::ActiveForm }
    if ($null -eq $Owner -and $null -ne $script:MainForm -and $script:MainForm.Visible) { $Owner = $script:MainForm }

    $font = (New-AppFont 9.75)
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
        default   { $script:Theme.Link }
    }
    $lblIcon = New-Object UiLabel -Property @{
        Text=[string]$glyph; Location="18,18"; Size="40,40"; TextAlign="MiddleCenter"
        Font=New-Object System.Drawing.Font("Segoe MDL2 Assets", 22); ForeColor=$glyphColor
    }

    $maxTextW = 470; $maxTextH = 400
    $flags = [System.Windows.Forms.TextFormatFlags]::WordBreak
    $sz = [UiText]::MeasureText($Text, $font, (New-Object System.Drawing.Size($maxTextW, 0)), $flags)
    $textW = [Math]::Max(220, [Math]::Min($maxTextW, $sz.Width + 6))
    if ($sz.Height -gt $maxTextH) {
        $textW = $maxTextW; $textH = $maxTextH
        $body = New-Object System.Windows.Forms.TextBox -Property @{
            Multiline=$true; ReadOnly=$true; ScrollBars="Vertical"; TabStop=$false; BorderStyle="None"; Font=$script:InputFont
            BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary; Text=($Text -replace "(?<!`r)`n", "`r`n")
        }
    } else {
        $textH = [Math]::Max(40, $sz.Height + 4)
        $body = New-Object UiLabel -Property @{ Text=$Text; ForeColor=$script:Theme.TextPrimary; UseMnemonic=$false; Font=$font }
        # The label breaks the lines a little earlier than the measurement above
        $textW += 6; $textH = [Math]::Max($textH, $body.GetPreferredSize((New-Object System.Drawing.Size($textW, 0))).Height + 2)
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
        $b = New-Object UiButton -Property @{ Text=$bd.T; Location="$x,$btnY"; Size="$btnW,32"; FlatStyle="Flat"; DialogResult=$bd.R }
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
    [void](Show-AppMessage "Language files are missing (app\lang\*.json). Please restore the 'app' folder next to the script." "Sort My Shots" "OK" "Error")
    # "exit" here would only leave this part file (it is dot-sourced) - the main script checks the flag
    $script:QuitApp = $true; return
}

# Single instance: a named mutex is instant and reliable (no slow process scan)
$script:InstanceMutex = New-Object System.Threading.Mutex($false, "Local\SortMyShots_SingleInstance")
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
