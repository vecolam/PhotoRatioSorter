# Sort My Shots - All dialogs except the main window
# Loaded by SortMyShots.ps1 (dot-sourced, shares its variables). Do not run on its own.

# ==============================================================================
# Dialogs
# ==============================================================================
function Show-CodecsDialog($Owner, [array]$HighlightMissing = @(), [bool]$AskProceed = $false) {
    $statuses = Get-InstalledCodecsStatus
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "CodecsDlgTitle"); Size="660,375"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=(New-AppFont 9.75)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    Set-DialogStyle $dlg

    $intro = if ($HighlightMissing.Count -gt 0) { Get-LocText "CodecsIntroMissing" } else { Get-LocText "CodecsIntroList" }
    $lbl = New-Object UiLabel -Property @{ Text=$intro; Location="15,12"; Size="615,36"; ForeColor=$script:Theme.TextPrimary }
    $dlg.Controls.Add($lbl)

    $y = 56; $focusBtn = $null
    foreach ($st in $statuses) {
        $c = $st.Codec
        $isNeededMissing = ($HighlightMissing | Where-Object { $_.Id -eq $c.Id }).Count -gt 0
        $lblN = New-Object UiLabel -Property @{ Text="$($c.Name)`n$($c.Note)"; Location="15,$y"; Size="360,36"; ForeColor=$script:Theme.TextPrimary }
        if ($isNeededMissing) { $lblN.Font = (New-AppFont 9 -Bold); $lblN.ForeColor = $script:Theme.ErrorText }
        
        $lblS = New-Object UiLabel -Property @{
            Text=$(if($st.Installed){ Get-LocText "CodecInstalled" }else{ Get-LocText "CodecMissing" })
            Location="380,$($y+6)"; Size="105,22"; TextAlign="MiddleCenter"; BorderStyle="None"; Font=(New-AppFont 9 -Bold)
            BackColor=[System.Drawing.Color]::Transparent
            ForeColor=$(if($st.Installed){$script:Theme.FilterBarText}else{$script:Theme.WarnBarText})
        }
        $btnStore = New-Object UiButton -Property @{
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
        $bCont = New-Object UiButton -Property @{ Text=(Get-LocText "BtnContinueAnyway"); Location="345,290"; Size="140,34"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
        $bCont.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $bCont.Add_Click({ $script:CodecProceed=$true; $dlg.Close() })
        $bCan = New-Object UiButton -Property @{ Text=(Get-LocText "BtnCancel"); Location="495,290"; Size="135,34"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
        $bCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $dlg.Controls.AddRange(@($bCont,$bCan)); $dlg.CancelButton=$bCan; $focusBtn=$bCan
    } else {
        $bOk = New-Object UiButton -Property @{ Text=(Get-LocText "BtnClose"); Location="510,290"; Size="120,34"; DialogResult="OK"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
        $bOk.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $dlg.Controls.Add($bOk); $dlg.AcceptButton=$bOk; $dlg.CancelButton=$bOk; $focusBtn=$bOk
    }
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $focusBtn })
    [void]$dlg.ShowDialog($Owner); $dlg.Dispose()
    return $script:CodecProceed
}

function Show-CreateSubfolderDialog($Owner, [string]$DriveRoot) {
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "DriveRootTitle"); Size="450,185"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=(New-AppFont 9.75)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    Set-DialogStyle $dlg

    $lbl = New-Object UiLabel -Property @{
        Text=(Get-LocText "DriveRootPrompt" $DriveRoot); Location="15,15"; Size="410,38"; ForeColor=$script:Theme.TextPrimary
    }
    $txt = New-Object System.Windows.Forms.TextBox -Property @{ Location="15,62"; Size="405,24"; MaxLength=80; Text=(Get-LocText "DriveRootDefaultName"); BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }

    $bOk = New-Object UiButton -Property @{ Text=(Get-LocText "BtnCreateAndUse"); Location="195,104"; Size="130,32"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText }
    $bOk.FlatAppearance.BorderSize = 0
    $bCan = New-Object UiButton -Property @{ Text=(Get-LocText "BtnCancel"); Location="333,104"; Size="87,32"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

    $script:SubRes = $null
    $bOk.Add_Click({
        $v = $txt.Text.Trim()
        if (-not (Test-ValidFolderName $v)) {
            [void](Show-AppMessage (Get-LocText "InvalidFolderMsg") (Get-LocText "InvalidFolderTitle") "OK" "Warning"); return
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
        Text=(Get-LocText "SettingsTitle"); Size="495,455"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=(New-AppFont 9.75)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    Set-DialogStyle $dlg

    # Language dropdown
    $lblLang = New-Object UiLabel -Property @{ Text=(Get-LocText "SettingsLangLabel"); Location="15,18"; Size="225,22"; ForeColor=$script:Theme.TextPrimary }
    $cmbLang = New-Object UiCombo -Property @{ FlatStyle="Flat"; Location="245,15"; Size="225,24"; DropDownStyle="DropDownList"; DisplayMember="Display"; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    [void]$cmbLang.Items.Add([PSCustomObject]@{ Code="Auto"; Display=(Get-LocText "SettingsLangAuto") })
    $selLangIdx = 0; $idxCounter = 1
    foreach ($entry in $script:AvailableLanguages.Values) {
        [void]$cmbLang.Items.Add([PSCustomObject]@{ Code=$entry.Code; Display="$($entry.Name) ($($entry.Code))" })
        if ($script:LanguageSetting.Equals($entry.Code, [System.StringComparison]::OrdinalIgnoreCase)) { $selLangIdx = $idxCounter }
        $idxCounter++
    }
    $cmbLang.SelectedIndex = $selLangIdx
    $lblLangNote = New-Object UiLabel -Property @{ Text=(Get-LocText "SettingsLangRestartNote"); Location="15,43"; Size="455,18"; ForeColor=$script:Theme.TextSecondary; Font=(New-AppFont 9) }

    # Max gap check limit
    $lbl1 = New-Object UiLabel -Property @{ Text=(Get-LocText "SettingsMaxGapLabel"); Location="15,74"; Size="225,22"; ForeColor=$script:Theme.TextPrimary }
    $txtLim = New-Object System.Windows.Forms.TextBox -Property @{ Location="245,71"; Size="115,24"; MaxLength=15; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    $chkNoLim = New-Object UiCheck -Property @{ Text=(Get-LocText "SettingsNoLimit"); Location="15,102"; Size="455,22"; ForeColor=$script:Theme.TextPrimary }
    if ($script:MaxCheckedRatio -ge 999.0) { $chkNoLim.Checked=$true; $txtLim.Enabled=$false; $txtLim.Text="3" }
    else { $txtLim.Text = Format-Num $script:MaxCheckedRatio }
    $chkNoLim.Add_CheckedChanged({ $txtLim.Enabled = (-not $chkNoLim.Checked) })
    $lblHint = New-Object UiLabel -Property @{ Text=(Get-LocText "SettingsGapHint"); Location="15,127"; Size="455,28"; ForeColor=$script:Theme.TextSecondary; Font=(New-AppFont 9) }

    # Boundary tolerance + live 1000 px example
    $lblTol = New-Object UiLabel -Property @{ Text=(Get-LocText "SettingsTolLabel"); Location="15,164"; Size="225,22"; ForeColor=$script:Theme.TextPrimary }
    $txtTol = New-Object System.Windows.Forms.TextBox -Property @{ Location="245,161"; Size="115,24"; MaxLength=12; Text=(Format-Num $script:RatioTolerance); BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    $lblTolExample = New-Object UiLabel -Property @{ Location="15,191"; Size="455,34"; ForeColor=$script:Theme.Link; Font=(New-AppFont 9 -Bold) }

    $updTolExample = {
        $cleanT = $txtTol.Text.Trim().Replace(',', '.')
        $tv = 0.0
        if ([double]::TryParse($cleanT, [System.Globalization.NumberStyles]::Float, $InvCulture, [ref]$tv) -and (-not [double]::IsNaN($tv)) -and (-not [double]::IsInfinity($tv)) -and $tv -ge 0.0 -and $tv -le 0.1) {
            # Short side change for a ratio change of tv: long * tv / ratio^2 (at 16:9 and long side 1000 / 6000 px)
            $px1000 = Format-Decimal (1000.0 * $tv / ($Ratio16x9 * $Ratio16x9)) "0.0"
            $px6000 = Format-Decimal (6000.0 * $tv / ($Ratio16x9 * $Ratio16x9)) "0.0"
            $lblTolExample.Text = (Get-LocText "SettingsTolExample" $px1000 $px6000)
            $lblTolExample.ForeColor = $script:Theme.Link
        } else {
            $lblTolExample.Text = (Get-LocText "SettingsTolInvalidPreview")
            $lblTolExample.ForeColor = $script:Theme.ErrorText
        }
    }
    $txtTol.Add_TextChanged($updTolExample)
    & $updTolExample

    $chkComma = New-Object UiCheck -Property @{ Text=(Get-LocText "SettingsPrefixComma"); Location="15,232"; Size="455,22"; Checked=$script:PrefixDecimalComma; ForeColor=$script:Theme.TextPrimary }

    $btnCodecs = New-Object UiButton -Property @{ Text=(Get-LocText "SettingsCodecsBtn"); Location="15,266"; Size="455,30"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $btnCodecs.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $btnCodecs.Add_Click({ [void](Show-CodecsDialog $dlg @() $false) })

    # Things used once: right-click entry in Explorer and factory reset
    $btnCtx = New-Object UiButton -Property @{ Text=(Get-ContextMenuButtonText); Location="15,302"; Size="225,30"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $btnCtx.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $btnCtx.Add_Click({ Switch-ContextMenu $dlg; $btnCtx.Text = (Get-ContextMenuButtonText) })
    $btnResetAll = New-Object UiButton -Property @{ Text=(Get-LocText "BtnReset"); Location="245,302"; Size="225,30"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $btnResetAll.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $script:ResetRequested = $false
    $btnResetAll.Add_Click({ $script:ResetRequested = $true; $dlg.Close() })

    $bOk = New-Object UiButton -Property @{ Text=(Get-LocText "BtnSave"); Location="275,366"; Size="95,32"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText }
    $bOk.FlatAppearance.BorderSize = 0
    $bCan = New-Object UiButton -Property @{ Text=(Get-LocText "BtnCancel"); Location="378,366"; Size="92,32"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $bOk.Add_Click({
        if ($chkNoLim.Checked) { $script:MaxCheckedRatio = 999.0 }
        else {
            $v = Parse-AspectRatioInput $txtLim.Text
            if ($null -eq $v -or $v -le 1.0 -or $v -gt 100.0) { [void](Show-AppMessage (Get-LocText "InvalidGapValMsg") (Get-LocText "InvalidValTitle") "OK" "Warning"); return }
            $script:MaxCheckedRatio = $v
        }
        $cleanT = $txtTol.Text.Trim().Replace(',', '.')
        $tv = 0.0
        if (-not ([double]::TryParse($cleanT, [System.Globalization.NumberStyles]::Float, $InvCulture, [ref]$tv)) -or [double]::IsNaN($tv) -or [double]::IsInfinity($tv) -or $tv -lt 0.0 -or $tv -gt 0.1) {
            [void](Show-AppMessage (Get-LocText "SettingsTolInvalid") (Get-LocText "InvalidValTitle") "OK" "Warning"); return
        }
        $script:RatioTolerance = $tv
        $script:PrefixDecimalComma = $chkComma.Checked; Update-PrefixTooltip
        $oldLang = $script:LanguageSetting
        if ($null -ne $cmbLang.SelectedItem) { $script:LanguageSetting = [string]$cmbLang.SelectedItem.Code }
        Save-Config; Update-AnomalyBanner; $dlg.DialogResult="OK"; $dlg.Close()
        # All window texts are created once at start, so a new language needs a restart - done automatically on request
        if ($script:LanguageSetting -ne $oldLang) {
            if ((Show-AppMessage (Get-LocText "SettingsLangRestartAsk") (Get-LocText "SettingsTitle") "YesNo" "Question" $form) -eq "Yes") {
                $script:RestartRequested = $true
                $form.Close()
            }
        }
    })
    $dlg.Controls.AddRange(@($lblLang,$cmbLang,$lblLangNote,$lbl1,$txtLim,$chkNoLim,$lblHint,$lblTol,$txtTol,$lblTolExample,$chkComma,$btnCodecs,$btnCtx,$btnResetAll,$bOk,$bCan))
    $dlg.AcceptButton=$bOk; $dlg.CancelButton=$bCan
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $bOk })
    [void]$dlg.ShowDialog($Owner); $dlg.Dispose()
    if ($script:ResetRequested) { $script:ResetRequested = $false; Reset-AllSettings }
}

function Show-AnomalyPromptDialog($Owner, $AnomalyInfo, $HealResult) {
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "AnomalyPromptTitle"); Size="560,310"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=(New-AppFont 9.75)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    Set-DialogStyle $dlg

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
        $bHeal = New-Object UiButton -Property @{ Text=(Get-LocText "BtnAutoAdjustNeighbor"); Location="$xBtn,195"; Size="200,38"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary; DialogResult="Yes" }
        $bHeal.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $dlg.Controls.Add($bHeal); $xBtn += 208
    }
    $bEdit = New-Object UiButton -Property @{ Text=(Get-LocText "BtnEditValueSign"); Location="$xBtn,195"; Size="175,38"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText; DialogResult="Retry" }
    $bEdit.FlatAppearance.BorderSize = 0
    $bKeep = New-Object UiButton -Property @{ Text=(Get-LocText "BtnKeepWithAnomaly"); Location="380,238"; Size="150,28"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextSecondary; DialogResult="Ignore" }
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
        Text=(Get-LocText "DeleteRuleTitle" $RuleToDelete.Name); Size="520,255"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=(New-AppFont 9.75)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    Set-DialogStyle $dlg

    $lbl = New-Object UiLabel -Property @{ Text=(Get-LocText "DeleteRulePrompt" $RuleToDelete.Name (Format-RuleCondition $RuleToDelete)); Location="15,15"; Size="480,45"; ForeColor=$script:Theme.TextPrimary }
    $dlg.Controls.Add($lbl); $y = 68; $script:DelChoice = "Cancel"
    if ($null -ne $leftCand) {
        $bL = New-Object UiButton -Property @{ Text=(Get-LocText "BtnExtendLower" $leftCand.Name (Format-RuleCondition $leftCand)); Location="15,$y"; Size="475,32"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
        $bL.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $bL.Add_Click({ $script:DelChoice="ExtendLeft"; $dlg.Close() }); $dlg.Controls.Add($bL); $y+=38
    }
    if ($null -ne $rightCand) {
        $bR = New-Object UiButton -Property @{ Text=(Get-LocText "BtnExtendHigher" $rightCand.Name (Format-RuleCondition $rightCand)); Location="15,$y"; Size="475,32"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
        $bR.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $bR.Add_Click({ $script:DelChoice="ExtendRight"; $dlg.Close() }); $dlg.Controls.Add($bR); $y+=38
    }
    $bGap = New-Object UiButton -Property @{ Text=(Get-LocText "BtnDeleteNoExtend"); Location="15,$y"; Size="280,32"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextSecondary }
    $bGap.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $bGap.Add_Click({ $script:DelChoice="DeleteOnly"; $dlg.Close() })
    $bCan = New-Object UiButton -Property @{ Text=(Get-LocText "BtnCancel"); Location="305,$y"; Size="185,32"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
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
        Text=$(if($isEdit){ Get-LocText "RuleDlgEditTitle" }else{ Get-LocText "RuleDlgNewTitle" }); Size="515,345"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=(New-AppFont 9.75)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    Set-DialogStyle $dlg

    $lName = New-Object UiLabel -Property @{ Text=(Get-LocText "RuleNameLabel"); Location="15,18"; Size="120,22"; ForeColor=$script:Theme.TextPrimary }
    $txtName = New-Object System.Windows.Forms.TextBox -Property @{ Location="140,15"; Size="345,24"; MaxLength=60; Text=$(if($isEdit){$ExistingRule.Name}else{ Get-LocText "RuleDlgDefaultName" }); BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    $lHint = New-Object UiLabel -Property @{ Text=(Get-LocText "RuleHint"); Location="15,47"; Size="475,20"; ForeColor=$script:Theme.TextSecondary; Font=(New-AppFont 9) }
    
    $lC1 = New-Object UiLabel -Property @{ Text=(Get-LocText "RuleCond1"); Location="15,78"; Size="120,22"; ForeColor=$script:Theme.TextPrimary }
    $cmbOp1 = New-Object UiCombo -Property @{ FlatStyle="Flat"; Location="140,75"; Size="95,24"; DropDownStyle="DropDownList"; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }; [void]$cmbOp1.Items.AddRange(@(">=", ">", "=", $noLimLabel))
    $txtV1 = New-Object System.Windows.Forms.TextBox -Property @{ Location="242,75"; Size="105,24"; MaxLength=20; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    $lblCalc1 = New-Object UiLabel -Property @{ Location="354,78"; Size="135,22"; Font=(New-AppFont 9 -Bold); ForeColor=$script:Theme.Link }
    
    $lC2 = New-Object UiLabel -Property @{ Text=(Get-LocText "RuleCond2"); Location="15,114"; Size="120,22"; ForeColor=$script:Theme.TextPrimary }
    $cmbOp2 = New-Object UiCombo -Property @{ FlatStyle="Flat"; Location="140,111"; Size="95,24"; DropDownStyle="DropDownList"; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }; [void]$cmbOp2.Items.AddRange(@("<", "<=", $noLimLabel))
    $txtV2 = New-Object System.Windows.Forms.TextBox -Property @{ Location="242,111"; Size="105,24"; MaxLength=20; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    $lblCalc2 = New-Object UiLabel -Property @{ Location="354,114"; Size="135,22"; Font=(New-AppFont 9 -Bold); ForeColor=$script:Theme.Link }

    if ($isEdit) {
        $cmbOp1.SelectedItem = if ($ExistingRule.Op1 -eq "none") { $noLimLabel } else { $ExistingRule.Op1 }
        $txtV1.Text = if ($ExistingRule.Op1 -eq "none") { "" } elseif (-not [string]::IsNullOrWhiteSpace($ExistingRule.Expr1)) { $ExistingRule.Expr1 } else { Format-Num $ExistingRule.Val1 }
        $cmbOp2.SelectedItem = if ($ExistingRule.Op2 -eq "none") { $noLimLabel } else { $ExistingRule.Op2 }
        $txtV2.Text = if ($ExistingRule.Op2 -eq "none") { "" } elseif (-not [string]::IsNullOrWhiteSpace($ExistingRule.Expr2)) { $ExistingRule.Expr2 } else { Format-Num $ExistingRule.Val2 }
    } else { $cmbOp1.SelectedItem="="; $txtV1.Text="16:9"; $cmbOp2.SelectedItem=$noLimLabel; $txtV2.Text="" }

    $lblPreview = New-Object UiLabel -Property @{ Location="15,148"; Size="470,44"; Font=(New-AppFont 9 -Bold) }
    $lDest = New-Object UiLabel -Property @{ Text=(Get-LocText "RuleTargetSubfolder"); Location="15,204"; Size="125,22"; ForeColor=$script:Theme.TextPrimary }
    $cmbDest = New-Object UiCombo -Property @{ FlatStyle="Flat"; Location="140,201"; Size="345,24"; MaxLength=80; DropDownStyle="DropDown"; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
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

    $btnOk = New-Object UiButton -Property @{ Text=(Get-LocText "BtnSaveRule"); Location="270,256"; Size="120,34"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText }
    $btnOk.FlatAppearance.BorderSize = 0
    $btnCan = New-Object UiButton -Property @{ Text=(Get-LocText "BtnCancel"); Location="398,256"; Size="87,34"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $btnCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $dlg.Controls.AddRange(@($lName,$txtName,$lHint,$lC1,$cmbOp1,$txtV1,$lblCalc1,$lC2,$cmbOp2,$txtV2,$lblCalc2,$lblPreview,$lDest,$cmbDest,$btnOk,$btnCan))

    $script:RuleDlgOutcome = $null
    $updPrev = {
        $o1 = [string]$cmbOp1.SelectedItem; $o2 = [string]$cmbOp2.SelectedItem; $isEq = ($o1 -eq "=")
        $txtV1.Enabled = ($o1 -ne $noLimLabel); $cmbOp2.Enabled = (-not $isEq); $txtV2.Enabled = ((-not $isEq) -and ($o2 -ne $noLimLabel))

        $res = Resolve-DialogRuleBounds $o1 $txtV1.Text $o2 $txtV2.Text $ExistingRule
        $invalidWord = Get-LocText "RuleInvalidWord"
        if ($o1 -eq $noLimLabel) { $lblCalc1.Text="" }
        elseif (-not [string]::IsNullOrWhiteSpace($res.Auto1)) { $lblCalc1.Text=$res.Auto1; $lblCalc1.ForeColor=$script:Theme.Link }
        else { $v1t = Parse-AspectRatioInput $txtV1.Text; $lblCalc1.Text = if($null -ne $v1t){"= $(Format-Num $v1t)"}else{$invalidWord}; $lblCalc1.ForeColor = if($null -ne $v1t){$script:Theme.Link}else{$script:Theme.ErrorText} }

        if ($isEq -or $o2 -eq $noLimLabel) { $lblCalc2.Text="" }
        elseif (-not [string]::IsNullOrWhiteSpace($res.Auto2)) { $lblCalc2.Text=$res.Auto2; $lblCalc2.ForeColor=$script:Theme.Link }
        else { $v2t = Parse-AspectRatioInput $txtV2.Text; $lblCalc2.Text = if($null -ne $v2t){"= $(Format-Num $v2t)"}else{$invalidWord}; $lblCalc2.ForeColor = if($null -ne $v2t){$script:Theme.Link}else{$script:Theme.ErrorText} }

        if (-not $res.Valid) { $lblPreview.Text=$res.Error; $lblPreview.ForeColor=$script:Theme.ErrorText; return }
        if ($res.Op1 -eq "=") { $lblPreview.Text=(Get-LocText "RulePrevExact" (Format-Num $res.Val1)); $lblPreview.ForeColor=$script:Theme.FilterBarText; return }
        if ($res.Op1 -eq "none" -and $res.Op2 -eq "none") {
            $lblPreview.Text=(Get-LocText "RulePrevAllWarn")
            $lblPreview.ForeColor=$script:Theme.WarnBarText; return
        }
        $rWord = Get-LocText "RatioLabel"
        $p1 = if ($res.Op1 -eq "none") { "" } else { "$rWord $($res.Op1) $(Format-Num $res.Val1)" }
        $p2 = if ($res.Op2 -eq "none") { "" } else { "$rWord $($res.Op2) $(Format-Num $res.Val2)" }
        $lblPreview.Text = (Get-LocText "RulePrevResult") + ((@($p1,$p2) | Where-Object {$_ -ne ""}) -join "  $(Get-LocText 'CondAndAlso')  "); $lblPreview.ForeColor=$script:Theme.FilterBarText
    }
    $cmbOp1.Add_SelectedIndexChanged($updPrev); $cmbOp2.Add_SelectedIndexChanged($updPrev); $txtV1.Add_TextChanged($updPrev); $txtV2.Add_TextChanged($updPrev); & $updPrev

    $btnOk.Add_Click({
        $rn = ($txtName.Text -replace '[\r\n\t]', ' ').Trim()
        if ([string]::IsNullOrWhiteSpace($rn)) { [void](Show-AppMessage (Get-LocText "MissingNameMsg") (Get-LocText "MissingNameTitle") "OK" "Warning"); return }
        $destFolder = $cmbDest.Text.Trim()
        if (-not (Test-ValidFolderName $destFolder)) { [void](Show-AppMessage (Get-LocText "InvalidSubfolderMsg" $destFolder) (Get-LocText "InvalidFolderTitle") "OK" "Warning"); return }

        $res = Resolve-DialogRuleBounds ([string]$cmbOp1.SelectedItem) $txtV1.Text ([string]$cmbOp2.SelectedItem) $txtV2.Text $ExistingRule
        if (-not $res.Valid) { [void](Show-AppMessage $res.Error (Get-LocText "InvalidRangeTitle") "OK" "Warning"); return }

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
                    Text=(Get-LocText "AllRatiosConflictTitle"); Size="520,225"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=(New-AppFont 9.75)
                    BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
                }
                Set-DialogStyle $dConf

                $lConf = New-Object UiLabel -Property @{ Text=(Get-LocText "AllRatiosConflictMsg"); Location="15,15"; Size="480,60"; ForeColor=$script:Theme.TextPrimary }
                $bAct = New-Object UiButton -Property @{ Text=(Get-LocText "BtnActivateDisableOthers"); Location="15,90"; Size="225,36"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText }
                $bAct.FlatAppearance.BorderSize = 0
                $bAct.Add_Click({ $dConf.DialogResult = [System.Windows.Forms.DialogResult]::Yes; $dConf.Close() })
                
                $bIna = New-Object UiButton -Property @{ Text=(Get-LocText "BtnSaveDisabled"); Location="250,90"; Size="240,36"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
                $bIna.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
                $bIna.Add_Click({ $dConf.DialogResult = [System.Windows.Forms.DialogResult]::No; $dConf.Close() })

                $bEd  = New-Object UiButton -Property @{ Text=(Get-LocText "BtnEditValueSign"); Location="15,136"; Size="475,32"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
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

# Also used for a new folder name (other title/prompt/button; the cursor starts in the text box)
function Show-RenameDialog($Owner, [string]$CurrentName, [string]$Title = "", [string]$Prompt = "", [string]$OkText = "") {
    if (-not $Title)  { $Title  = Get-LocText "RenameDlgTitle" }
    if (-not $Prompt) { $Prompt = Get-LocText "RenameDlgPrompt" }
    if (-not $OkText) { $OkText = Get-LocText "BtnRename" }
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=$Title; Size="380,155"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=(New-AppFont 9.75)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    Set-DialogStyle $dlg

    $lbl = New-Object UiLabel -Property @{ Text=$Prompt; Location="15,14"; Size="340,22"; ForeColor=$script:Theme.TextPrimary }
    $txt = New-Object System.Windows.Forms.TextBox -Property @{ Text=$CurrentName; Location="15,42"; Size="335,24"; MaxLength=80; BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary }
    
    $b1 = New-Object UiButton -Property @{ Text=$OkText; Location="145,78"; Size="115,28"; DialogResult="OK"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText }
    $b1.FlatAppearance.BorderSize = 0
    $b2 = New-Object UiButton -Property @{ Text=(Get-LocText "BtnCancel"); Location="265,78"; Size="85,28"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $b2.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

    $dlg.Controls.AddRange(@($lbl,$txt,$b1,$b2)); $dlg.AcceptButton=$b1; $dlg.CancelButton=$b2
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $txt; $txt.SelectAll() })
    $r = $dlg.ShowDialog($Owner); $val = $txt.Text.Trim(); $dlg.Dispose()
    if ($r -eq [System.Windows.Forms.DialogResult]::OK) { return $val }
    return $null
}

function Show-DuplicateDialog($Owner, $DuplicateItems) {
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "DupDlgTitle" $DuplicateItems.Count); Size="700,440"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=(New-AppFont 9.75)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    Set-DialogStyle $dlg

    $lbl = New-Object UiLabel -Property @{ Location="15,15"; Size="655,42"; Text=(Get-LocText "DupDlgPrompt"); ForeColor=$script:Theme.TextPrimary }
    $txt = New-Object System.Windows.Forms.TextBox -Property @{
        Location="15,62"; Size="655,270"; Multiline=$true; ReadOnly=$true; ScrollBars="Both"; WordWrap=$false; TabStop=$false
        BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary
    }
    $txt.Text = ($DuplicateItems | ForEach-Object { "$($_.SourceName)  --->  $($_.TargetFolderName)\$($_.SourceName)" }) -join "`r`n"
    
    $bRen = New-Object UiButton -Property @{ Text=(Get-LocText "BtnDupRename"); Location="15,348"; Size="170,36"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText; DialogResult="Yes" }
    $bRen.FlatAppearance.BorderSize = 0
    $bSkp = New-Object UiButton -Property @{ Text=(Get-LocText "BtnDupSkip"); Location="195,348"; Size="150,36"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary; DialogResult="No" }
    $bSkp.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $bOvr = New-Object UiButton -Property @{ Text=(Get-LocText "BtnDupOverwrite"); Location="355,348"; Size="150,36"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary; DialogResult="Retry" }
    $bOvr.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $bCan = New-Object UiButton -Property @{ Text=(Get-LocText "BtnCancelAction"); Location="540,348"; Size="130,36"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

    $dlg.Controls.AddRange(@($lbl,$txt,$bRen,$bSkp,$bOvr,$bCan)); $dlg.AcceptButton=$bRen; $dlg.CancelButton=$bCan
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $bRen })
    $res = $dlg.ShowDialog($Owner); $dlg.Dispose()
    switch ($res) { ([System.Windows.Forms.DialogResult]::Yes) { "Rename" } ([System.Windows.Forms.DialogResult]::No) { "Skip" } ([System.Windows.Forms.DialogResult]::Retry) { "Overwrite" } default { "Cancel" } }
}

function Show-ChangedPrefixDialog($Owner, $ChangedItems) {
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "ChangedPrefixTitle" $ChangedItems.Count); Size="700,440"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=(New-AppFont 9.75)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    Set-DialogStyle $dlg

    $lbl = New-Object UiLabel -Property @{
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

    $bRep = New-Object UiButton -Property @{ Text=(Get-LocText "BtnReplacePrefix"); Location="15,348"; Size="215,36"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText; DialogResult="Yes" }
    $bRep.FlatAppearance.BorderSize = 0
    $bKeep = New-Object UiButton -Property @{ Text=(Get-LocText "BtnKeepOriginalNames"); Location="240,348"; Size="195,36"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary; DialogResult="No" }
    $bKeep.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $bCan = New-Object UiButton -Property @{ Text=(Get-LocText "BtnCancelAction"); Location="540,348"; Size="130,36"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

    $dlg.Controls.AddRange(@($lbl,$txt,$bRep,$bKeep,$bCan)); $dlg.AcceptButton=$bRep; $dlg.CancelButton=$bCan
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $bRep })
    $res = $dlg.ShowDialog($Owner); $dlg.Dispose()
    switch ($res) { ([System.Windows.Forms.DialogResult]::Yes) { "Replace" } ([System.Windows.Forms.DialogResult]::No) { "Keep" } default { "Cancel" } }
}

function Show-SquareOrientationDialog($Owner, $SquareItems, [bool]$HasSecondLevel = $false) {
    $fSquare = Get-LocText "FolderSquare"
    $fLand   = Get-LocText "FolderLandscape"
    $fPort   = Get-LocText "FolderPortrait"

    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "SquareDlgTitle" $SquareItems.Count); Size="700,455"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=(New-AppFont 9.75)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    Set-DialogStyle $dlg

    $lbl = New-Object UiLabel -Property @{
        Location="15,15"; Size="655,44"; Text=(Get-LocText $(if ($HasSecondLevel) { "SquareDlgPrompt" } else { "SquareDlgPromptOne" }) $fSquare $fLand $fPort); ForeColor=$script:Theme.TextPrimary
    }
    $txt = New-Object System.Windows.Forms.TextBox -Property @{
        Location="15,64"; Size="655,245"; Multiline=$true; ReadOnly=$true; ScrollBars="Both"; WordWrap=$false; TabStop=$false
        BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary
    }
    $txt.Text = ($SquareItems | ForEach-Object {
        $ratioTxt = Format-Decimal $_.Ratio "0.00"
        "$($_.TargetFileName)  [$($_.Dim), $ratioTxt]  --->  $($_.TargetFolderName)"
    }) -join "`r`n"

    $script:SquareActChoice = "Cancel"
    $bKeep = New-Object UiButton -Property @{ Text=(Get-LocText "BtnSquareKeep" $fSquare); Location="15,322"; Size="205,34"; FlatStyle="Flat"; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText }
    $bKeep.FlatAppearance.BorderSize = 0
    $bKeep.Add_Click({ $script:SquareActChoice = "Square"; $dlg.DialogResult = "OK"; $dlg.Close() })

    $bLand = New-Object UiButton -Property @{ Text=(Get-LocText "BtnSquareInto" $fLand); Location="230,322"; Size="140,34"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bLand.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $bLand.Add_Click({ $script:SquareActChoice = "Landscape"; $dlg.DialogResult = "OK"; $dlg.Close() })

    $bPort = New-Object UiButton -Property @{ Text=(Get-LocText "BtnSquareInto" $fPort); Location="380,322"; Size="140,34"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bPort.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $bPort.Add_Click({ $script:SquareActChoice = "Portrait"; $dlg.DialogResult = "OK"; $dlg.Close() })

    $bCan = New-Object UiButton -Property @{ Text=(Get-LocText "BtnCancelAction"); Location="540,368"; Size="130,34"; DialogResult="Cancel"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder

    $bSkip = New-Object UiButton -Property @{ Text=(Get-LocText "BtnSquareSkip"); Location="15,368"; Size="205,34"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bSkip.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $bSkip.Add_Click({ $script:SquareActChoice = "Skip"; $dlg.DialogResult = "OK"; $dlg.Close() })

    $dlg.Controls.AddRange(@($lbl,$txt,$bKeep,$bLand,$bPort,$bSkip,$bCan))
    if ($HasSecondLevel) {
        $bNoOrient = New-Object UiButton -Property @{ Text=(Get-LocText "BtnSquareNoOrient"); Location="230,368"; Size="290,34"; FlatStyle="Flat"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
        $bNoOrient.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $bNoOrient.Add_Click({ $script:SquareActChoice = "NoOrient"; $dlg.DialogResult = "OK"; $dlg.Close() })
        $dlg.Controls.Add($bNoOrient)
    }

    $dlg.AcceptButton = $bKeep; $dlg.CancelButton = $bCan
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $bKeep })
    $res = $dlg.ShowDialog($Owner); $dlg.Dispose()
    if ($res -ne [System.Windows.Forms.DialogResult]::OK) { return "Cancel" }
    return $script:SquareActChoice
}

function Show-SummaryDialog($Owner, [string]$SummaryText, [int]$ErrorCount, [bool]$HasAnomaliesInRun, [string]$Title = "") {
    $dlgTitle = if (-not [string]::IsNullOrWhiteSpace($Title)) { $Title }
                elseif ($ErrorCount -gt 0) { Get-LocText "SumTitleErrors" }
                elseif ($HasAnomaliesInRun) { Get-LocText "SumTitleAnomalies" }
                else { Get-LocText "SumTitleOk" }

    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=$dlgTitle; Size="680,470"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=(New-AppFont 9.75)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    Set-DialogStyle $dlg

    $txt = New-Object System.Windows.Forms.TextBox -Property @{
        Location="15,15"; Size="635,360"; Multiline=$true; ReadOnly=$true; ScrollBars="Both"; WordWrap=$false; TabStop=$false
        BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary; Text=$SummaryText
    }
    $dlg.Controls.Add($txt)

    if ($ErrorCount -gt 0 -and (Test-Path -LiteralPath $LogPath)) {
        $bLog = New-Object UiButton -Property @{
            Text=(Get-LocText "BtnOpenErrorLog"); Location="15,388"; Size="155,34"; FlatStyle="Flat"
            BackColor=$script:Theme.WarnBarBg; ForeColor=$script:Theme.WarnBarText
        }
        $bLog.FlatAppearance.BorderColor = $script:Theme.WarnBarBorder
        $bLog.Add_Click({ Start-Process notepad.exe -ArgumentList "`"$LogPath`"" })
        $dlg.Controls.Add($bLog)
    }

    $bOk = New-Object UiButton -Property @{
        Text=(Get-LocText "BtnOK"); Location="530,388"; Size="120,34"; DialogResult="OK"; FlatStyle="Flat"
        BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText
    }
    $bOk.FlatAppearance.BorderSize = 0
    $dlg.Controls.Add($bOk); $dlg.AcceptButton=$bOk; $dlg.CancelButton=$bOk
    $dlg.Add_Shown({ Clear-DialogTextSelection $dlg $bOk })
    [void]$dlg.ShowDialog($Owner); $dlg.Dispose()
}

# Help: a few short tabs. The content is in the language files (HelpTabs): every tab has a headline and items -
# { Text }, { Note } (gray), { Step, Text } (numbered) or { Row, Text, Ratio } (a table row, optionally with a frame in that ratio).
function Show-HelpDialog($Owner) {
    $wa = [System.Windows.Forms.Screen]::FromControl($Owner).WorkingArea
    $dlg = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "HelpTitle"); ClientSize=(New-Object System.Drawing.Size([Math]::Min(900, $wa.Width - 40), [Math]::Min(680, $wa.Height - 80))); MinimumSize="720,420"; StartPosition="CenterParent"
        FormBorderStyle="Sizable"; MaximizeBox=$true; MinimizeBox=$false; ShowInTaskbar=$false; Font=(New-AppFont 9.75); BackColor=$script:Theme.CardBg; ForeColor=$script:Theme.TextPrimary; KeyPreview=$true
    }
    if ($null -ne $script:WindowIcon) { $dlg.Icon = $script:WindowIcon }
    Set-DialogDarkTitle $dlg; Set-TopBarTitle $dlg

    $bar  = New-Object System.Windows.Forms.Panel -Property @{ Dock="Top"; Height=58; BackColor=$script:Theme.TopBar }
    $page = New-Object System.Windows.Forms.Panel -Property @{ Dock="Fill"; AutoScroll=$true; BackColor=$script:Theme.CardBg; TabStop=$true }
    Set-ScrollTheme $page
    $foot = New-Object System.Windows.Forms.Panel -Property @{ Dock="Bottom"; Height=72; BackColor=$script:Theme.CardBg }
    $dlg.Controls.AddRange(@($page, $foot, $bar))
    $script:HelpUi = @{ Bar=$bar; Page=$page; Tabs=@(); Lines=@() }

    $x = 24
    for ($i = 0; $i -lt $script:LocHelp.Count; $i++) {
        $t = [string]$script:LocHelp[$i].Tab
        $b = New-TabButton $t $false; $b.SetBounds($x, 9, (Get-TabWidth $t), 36); $b.Tag = $i; $x += $b.Width + 2
        $b.Add_Click({ Show-HelpTab ([int]$this.Tag) })
        $bar.Controls.Add($b); $script:HelpUi.Tabs += $b
    }

    # Author and a link to new versions (GitHub Releases)
    $lblAbout = New-Object UiLabel -Property @{ Text=(Get-LocText "HelpAbout" $AppVersion $AppAuthor); AutoSize=$true; UseMnemonic=$false; ForeColor=$script:Theme.TextSecondary; Font=$dlg.Font; Location="37,27" }
    $lnkReleases = New-Object UiLink -Property @{ Text=(Get-LocText "HelpReleasesLink"); AutoSize=$true; LinkBehavior="HoverUnderline"; LinkColor=$script:Theme.Link; ActiveLinkColor=$script:Theme.Link; Tag=$AppReleasesUrl }
    $lnkReleases.Location = New-Object System.Drawing.Point((37 + $lblAbout.GetPreferredSize([System.Drawing.Size]::Empty).Width + 8), 27)
    $toolTip.SetToolTip($lnkReleases, $AppReleasesUrl)
    $lnkReleases.Add_LinkClicked({ try { Start-Process ([string]$this.Tag) } catch {} })
    $bOk = New-Object UiButton -Property @{ Text=(Get-LocText "BtnClose"); Size="130,42"; DialogResult="OK"; Radius=9; BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary; Font=(New-AppFont 11.25 -Bold); Anchor=[System.Windows.Forms.AnchorStyles]"Top,Right" }
    $bOk.FlatAppearance.BorderSize = 0; $bOk.FlatAppearance.MouseOverBackColor = $script:Theme.ButtonHover
    $bOk.Location = New-Object System.Drawing.Point(($foot.ClientSize.Width - 170), 12)
    $foot.Controls.AddRange(@($lblAbout, $lnkReleases, $bOk))
    $dlg.AcceptButton = $bOk; $dlg.CancelButton = $bOk
    # Ctrl+Tab goes to the next tab
    $dlg.Add_KeyDown({ param($s, $e); if ($e.Control -and $e.KeyCode -eq "Tab") { $e.Handled = $true; $n = $script:LocHelp.Count; Show-HelpTab (($script:HelpUi.Index + $(if ($e.Shift) { $n - 1 } else { 1 })) % $n) } })
    $page.Add_Resize({ Set-HelpLayout })
    $dlg.Add_Shown({ $bOk.Focus() })
    Show-HelpTab 0
    [void]$dlg.ShowDialog($Owner); $dlg.Dispose(); $script:HelpUi = $null
}
function Show-HelpTab([int]$Index) {
    $ui = $script:HelpUi; $ui.Index = $Index
    for ($i = 0; $i -lt $ui.Tabs.Count; $i++) {
        $on = ($i -eq $Index); $b = $ui.Tabs[$i]
        $b.Font = if ($on) { $fontTabOn } else { $fontTab }; $b.BackColor = if ($on) { $script:Theme.TabBg } else { $script:Theme.TopBar }
        $b.ForeColor = if ($on) { $script:Theme.TabText } else { $script:Theme.TopText }; $b.FlatAppearance.MouseOverBackColor = if ($on) { $script:Theme.TabBg } else { $script:Theme.TopHover }
    }
    $page = $ui.Page; $tab = $script:LocHelp[$Index]
    $page.SuspendLayout(); $page.AutoScrollPosition = New-Object System.Drawing.Point(0, 0)
    while ($page.Controls.Count -gt 0) { $o = $page.Controls[0]; $page.Controls.RemoveAt(0); $o.Dispose() }
    $mk = { param($Text, $Font, $Color) $l = New-Object UiLabel -Property @{ Text=[string]$Text; Font=$Font; ForeColor=$Color; UseMnemonic=$false }; $page.Controls.Add($l); return $l }
    $T = $script:Theme; $fText = New-AppFont 11.25; $fBold = New-AppFont 11.25 -Bold
    $lines = @(, @("head", (& $mk $tab.Title (New-AppFont 27 -Display) $T.TextPrimary))); $n = 0
    foreach ($it in $tab.Items) {
        if ($it.Step) { $n++; $lines += , @("step", (& $mk $n (New-AppFont 27 -Display) $T.Shape), (& $mk $it.Step (New-AppFont 13.5 -Bold) $T.TextPrimary), (& $mk $it.Text $fText $T.TextPrimary)) }
        elseif ($it.Row) {
            $shape = $null; if ($it.Ratio) { $shape = New-Object UiShape -Property @{ Ratio=[double]$it.Ratio; ForeColor=$T.Shape }; $page.Controls.Add($shape) }
            $line = New-Object UiLabel -Property @{ BackColor=$T.CardBorder }; $page.Controls.Add($line)
            $lines += , @("row", (& $mk $it.Row $fBold $T.TextPrimary), (& $mk $it.Text $fText $T.TextSecondary), $line, $shape)
        }
        elseif ($it.Note) { $lines += , @("text", (& $mk $it.Note $fText $T.TextSecondary)) }
        else { $lines += , @("text", (& $mk $it.Text $fText $T.TextPrimary)) }
    }
    $ui.Lines = $lines
    Set-HelpLayout
    $page.ResumeLayout()
}
function Set-HelpLayout {
    $ui = $script:HelpUi; if ($null -eq $ui -or $ui.Lines.Count -eq 0) { return }
    $L = 36; $W = $ui.Page.Width - 2 * $L - [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth
    $place = { param($Ctl, $X, $Y, $MaxW) $h = $Ctl.GetPreferredSize((New-Object System.Drawing.Size($MaxW, 0))).Height; $Ctl.SetBounds($X, $Y, $MaxW, $h); return $h }
    $y = 24 + $ui.Page.AutoScrollPosition.Y; $prev = ""
    $hasShape = @($ui.Lines | Where-Object { $_[0] -eq "row" -and $null -ne $_[4] }).Count -gt 0
    foreach ($r in $ui.Lines) {
        switch ($r[0]) {
            "head" { $y += (& $place $r[1] ($L - 4) $y $W) + 10 }
            "step" { [void](& $place $r[1] ($L - 2) ($y - 4) 52); $h = & $place $r[2] ($L + 54) $y ($W - 54); $h += & $place $r[3] ($L + 54) ($y + $h + 2) ($W - 54); $y += $h + 22 }
            "row"  {
                $x = $L; if ($hasShape) { if ($null -ne $r[4]) { $r[4].SetBounds($L, ($y + 9), 66, 22) }; $x += 86 }
                $cw = 210; $h = [Math]::Max((& $place $r[1] $x ($y + 10) $cw), (& $place $r[2] ($x + $cw + 10) ($y + 10) ($W - ($x - $L) - $cw - 10)))
                $r[3].SetBounds($L, ($y + $h + 20), $W, 1); $y += $h + 21
            }
            "text" { if ($prev -eq "row") { $y += 16 }; $y += (& $place $r[1] ($L - 2) $y ([Math]::Min($W, 720))) + 12 }
        }
        $prev = $r[0]
    }
}
