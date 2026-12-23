# Sort My Shots - Start/Stop button: analysis, confirmation, sorting, Undo history
# Loaded by SortMyShots.ps1 (dot-sourced, shares its variables). Do not run on its own.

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
        [void](Show-AppMessage (Get-LocText "ErrInvalidSource") (Get-LocText "ErrorTitle") "OK" "Error"); return
    }

    $isRenameOnly   = $rdoRenameOnly.Checked
    $isMove         = $rdoMove.Checked
    $useRatioPrefix = ($isRenameOnly -or $chkPrefixRatio.Checked)
    $eachSubMode    = ($rdoDestEachSub.Checked -and (-not $isRenameOnly))
    $noSubMode      = ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked -and (-not $isRenameOnly))

    if (-not $eachSubMode -and (-not $isRenameOnly)) {
        if (-not (Test-ValidDirectoryPath $targetRoot)) {
            [void](Show-AppMessage (Get-LocText "ErrInvalidTarget") (Get-LocText "ErrorTitle") "OK" "Error"); return
        }

        if ($noSubMode -and $sourceDir.TrimEnd('\').Equals($targetRoot.TrimEnd('\'), [System.StringComparison]::OrdinalIgnoreCase)) {
            [void](Show-AppMessage (Get-LocText "ErrSameFolderNoSub") (Get-LocText "WarningTitle") "OK" "Warning"); return
        }

        if ($noSubMode -and (Test-IsDriveRoot $targetRoot)) {
            $newSub = Show-CreateSubfolderDialog $form $targetRoot
            if ([string]::IsNullOrWhiteSpace($newSub)) { return }
            $targetRoot = Join-Path $targetRoot $newSub
            Set-PathBoxDisplay $targetRoot $false
            Refresh-FolderUI
        }
    }

    # What has to be known about each photo: ratio (rules, prefix), orientation, date
    $useRules  = ((-not $isRenameOnly) -and (Test-SortUses "ratio"))
    $needOrient = ((-not $isRenameOnly) -and (-not $noSubMode) -and (Test-SortUses "orientation"))
    $needDate   = ((-not $isRenameOnly) -and (-not $noSubMode) -and (Test-SortUses "date"))
    $activeRules = @()
    $rulesNeedRatio = $useRules
    if ($useRules) {
        $activeRules = @($script:Rules | Where-Object { $_.Active })
        if ($activeRules.Count -eq 0) { [void](Show-AppMessage (Get-LocText "ErrNoActiveRule") (Get-LocText "ErrorTitle") "OK" "Error"); return }
        if (-not $noSubMode) {
            foreach ($ar in $activeRules) { if (-not (Test-ValidFolderName $ar.TargetFolder)) { [void](Show-AppMessage (Get-LocText "ErrRuleInvalidFolder" $ar.Name) (Get-LocText "ErrorTitle") "OK" "Error"); return } }
        }

        $allRulesAct = @($activeRules | Where-Object { Test-IsAllRatiosRule $_ })
        if ($allRulesAct.Count -gt 0 -and $activeRules.Count -gt 1) {
            [void](Show-AppMessage (Get-LocText "ErrAllRatiosWithOthers") (Get-LocText "ErrorTitle") "OK" "Error"); return
        }
        if ($allRulesAct.Count -eq 1) { $rulesNeedRatio = $false }
    }
    $needDims = ($rulesNeedRatio -or $useRatioPrefix -or $needOrient)
    $skipDimCheck = (-not $needDims -and (-not $needDate))   # nothing has to be read from the files

    $incSub = ($chkSubfolders.Checked -or $eachSubMode)
    if ((Get-ScanKey) -ne $script:LastScannedKey) { Invoke-ScanFolderTypes; $script:StartAfterScan = $true; return }

    if ($script:TypeCheckBoxes.Count -eq 0) {
        [void](Show-AppMessage (Get-LocText "ErrNoSupportedPhotos") (Get-LocText "DoneTitle") "OK" "Information"); return
    }
    $allowedExts = @($script:TypeCheckBoxes | Where-Object { $_.Checked } | ForEach-Object { [string]$_.Tag })
    if ($allowedExts.Count -eq 0) {
        [void](Show-AppMessage (Get-LocText "ErrNoTypeChecked") (Get-LocText "WarningTitle") "OK" "Warning"); return
    }

    if (-not $skipDimCheck) {
        $missingCodecs = Get-MissingCodecsForExts $allowedExts
        if ($missingCodecs.Count -gt 0) {
            if (-not (Show-CodecsDialog $form $missingCodecs $true)) { return }
        }
    }

    $script:SaveDelayTimer.Stop(); $script:SavePending = $false; Save-Config
    Start-ErrorLogSection "Sort/Rename"

    $script:CancelRequested = $false; Set-RunningUI $true
    try {
        $lblStatus.Text = (Get-LocText "StatusSearching"); $progressBar.Value = 0; [System.Windows.Forms.Application]::DoEvents()
        $skipFilter = if ($incSub) { Get-SkipFilter $sourceDir $targetRoot } else { $null }

        $imageFiles = New-Object System.Collections.Generic.List[System.IO.FileInfo]
        $opt = if ($incSub) { [System.IO.SearchOption]::AllDirectories } else { [System.IO.SearchOption]::TopDirectoryOnly }
        try {
            $enum = [System.IO.Directory]::EnumerateFiles($sourceDir, "*.*", $opt)
            foreach ($filePath in $enum) {
                $ext = [System.IO.Path]::GetExtension($filePath).ToLowerInvariant()
                if ($allowedExts -contains $ext) {
                    if ($incSub -and (Test-InBackupDir ([System.IO.Path]::GetDirectoryName($filePath)))) { continue }
                    if (Test-SkipDir ([System.IO.Path]::GetDirectoryName($filePath)) $skipFilter) { continue }
                    $imageFiles.Add([System.IO.FileInfo]::new($filePath))
                }
            }
        } catch {
            Write-ErrorLog "File enumeration error: $($_.Exception.Message)"
        }

        if ($imageFiles.Count -eq 0) { [void](Show-AppMessage (Get-LocText "ErrNoFilesForTypes") (Get-LocText "DoneTitle") "OK" "Information"); return }

        $progressBar.Maximum = $imageFiles.Count; $progressBar.Value = 0
        $swAnalyze = [System.Diagnostics.Stopwatch]::StartNew()
        $rawPlan = New-Object System.Collections.Generic.List[object]
        $changedPrefixItems = New-Object System.Collections.Generic.List[object]
        $gapPhotos = New-Object System.Collections.Generic.List[object]
        $overlapPhotos = New-Object System.Collections.Generic.List[object]
        $errCnt = 0; $alreadyOkCnt = 0

        for ($idx = 0; $idx -lt $imageFiles.Count; $idx++) {
            [System.Windows.Forms.Application]::DoEvents()
            if ($script:CancelRequested) { break }
            $file = $imageFiles[$idx]; $progressBar.Value = $idx + 1

            $chosen = $null; $ratio = 0.0; $orient = ""; $date = ""
            if ($skipDimCheck) {
                $lblStatus.Text = (Get-LocText "StatusPreparing" ($idx+1) $imageFiles.Count $file.Name)
            } else {
                $lblStatus.Text = (Get-LocText "StatusAnalyzing" ($idx+1) $imageFiles.Count $file.Name) + (Format-Eta $swAnalyze $idx $imageFiles.Count)
                $w = 0.0; $h = 0.0; $readErr = ""
                try { $inf = Get-ImageInfoCached $file; $w = $inf.W; $h = $inf.H; $date = $inf.Date } catch { $readErr = $_.Exception.Message }
                if (-not $date) { $date = Get-DateFromName $file.Name }
                # An unreadable photo can still be sorted by the date in its name
                if ($readErr -and ($needDims -or (-not $date))) { $errCnt++; Write-ErrorLog "Read error '$($file.FullName)': $readErr"; continue }
                if ($needDims) {
                    if ($w -le 0 -or $h -le 0) { $errCnt++; Write-ErrorLog "Invalid image dimensions '$($file.FullName)'"; continue }
                    $ratio = [Math]::Max($w, $h) / [Math]::Min($w, $h)
                    $orient = Get-OrientationKey $w $h
                }
            }
            if ($useRules) {
                if (-not $rulesNeedRatio) { $chosen = $activeRules[0] }
                else {
                    $hitRules = @($activeRules | Where-Object { Test-RuleMatch $_ $ratio })
                    if ($hitRules.Count -eq 0) { $gapPhotos.Add([PSCustomObject]@{ Name=$file.Name; Ratio=$ratio; Dim="$([int]$w)x$([int]$h)" }); continue }
                    $chosen = $hitRules[0]
                    if ($hitRules.Count -gt 1) {
                        $overlapPhotos.Add([PSCustomObject]@{ Name=$file.Name; Ratio=$ratio; Dim="$([int]$w)x$([int]$h)"; Rules=(($hitRules|ForEach-Object{$_.Name}) -join " + "); DestFolder=$(if($noSubMode){ Get-LocText "LabelDirect" }else{$chosen.TargetFolder.Trim()}) })
                    }
                }
            }

            $targetFileName = $file.Name
            $changedPrefixInfo = $null
            if ($useRatioPrefix) {
                $newPrefix = Format-RatioPrefix $ratio
                $split = Split-RatioPrefix $file.Name
                if ($split.HasPrefix) {
                    if (Test-SameRatioPrefix $split.Prefix $newPrefix) {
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
                $ruleFolder = if ($null -ne $chosen) { $chosen.TargetFolder } else { "" }
                $tfn = if ($noSubMode) { Get-LocText "LabelDirect" } else { Get-LevelPath $ruleFolder $orient $date $file.Extension }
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

            $ruleFolderForPlan = if ($null -ne $chosen) { $chosen.TargetFolder } else { "" }
            $dimTxt = if ($needDims) { "$([int]$w)x$([int]$h)" } else { "" }
            $rawPlan.Add([PSCustomObject]@{ SourceFile=$file; TargetFolderName=$tfn; DestDir=$destDir; DestPath=$destPath; TargetFileName=$targetFileName; ChangedPrefixInfo=$changedPrefixInfo; NoDate=($needDate -and -not $date); RuleFolder=$ruleFolderForPlan; Orientation=$orient; Date=$date; Dim=$dimTxt; Ratio=$ratio })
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
                [void](Show-AppMessage (Get-LocText "RenameAllAlreadyOk" $alreadyOkCnt) (Get-LocText "DoneTitle") "OK" "Information")
                $lblStatus.Text = (Get-LocText "StatusAllAlreadyOk" $imageFiles.Count $alreadyOkCnt)
            } else {
                $msgEmpty = (Get-LocText "MsgNoMatches")
                if ($gapPhotos.Count -gt 0) { $msgEmpty += (Get-LocText "MsgOutOfRulesKept" $gapPhotos.Count) }
                [void](Show-AppMessage $msgEmpty (Get-LocText "DoneTitle") "OK" "Information")
                $lblStatus.Text = (Get-LocText "StatusDoneZero" $imageFiles.Count $gapPhotos.Count)
            }
            return
        }

        $prefixAct = "Replace"
        if ($changedPrefixItems.Count -gt 0) {
            $prefixAct = Show-ChangedPrefixDialog $form $changedPrefixItems
            if ($prefixAct -eq "Cancel") { $lblStatus.Text = (Get-LocText "StatusCanceledUser"); return }
        }

        $squareAct = "Square"
        $squareItems = @($rawPlan | Where-Object { $needOrient -and $_.Orientation -eq "Square" })
        if ($squareItems.Count -gt 0) {
            $hasSecondLevel = (@(Get-ActiveSortLevels | Where-Object { $_ -ne "orientation" }).Count -gt 0)
            $squareAct = Show-SquareOrientationDialog $form $squareItems $hasSecondLevel
            if ($squareAct -eq "Cancel") { $lblStatus.Text = (Get-LocText "StatusCanceledUser"); return }
        }

        $plan = New-Object System.Collections.Generic.List[object]
        $dups = New-Object System.Collections.Generic.List[object]
        $planned = @{}
        $skippedSquareCnt = 0
        $sameNameCnt = 0; $skipDup = 0; $existingCnt = 0

        foreach ($rp in $rawPlan) {
            if ($prefixAct -eq "Keep" -and $null -ne $rp.ChangedPrefixInfo) {
                $rp.TargetFileName = $rp.SourceFile.Name
                $rp.DestPath = Join-Path $rp.DestDir $rp.SourceFile.Name
                if ($rp.SourceFile.FullName.Equals($rp.DestPath, [System.StringComparison]::OrdinalIgnoreCase)) {
                    $alreadyOkCnt++
                    continue
                }
            }

            if ($needOrient -and $rp.Orientation -eq "Square" -and $squareAct -ne "Square") {
                if ($squareAct -eq "Skip") {
                    $skippedSquareCnt++
                    continue
                }
                $newOrient = if ($squareAct -eq "NoOrient") { "" } else { $squareAct }
                $newTfn = Get-LevelPath $rp.RuleFolder $newOrient $rp.Date $rp.SourceFile.Extension
                $newDestDir = if ($eachSubMode) {
                    if ($newTfn) { Join-Path $rp.SourceFile.DirectoryName $newTfn } else { $rp.SourceFile.DirectoryName }
                } else {
                    if ($newTfn) { Join-Path $targetRoot $newTfn } else { $targetRoot }
                }
                $newDestPath = Join-Path $newDestDir $rp.TargetFileName
                if ($newDestPath.Length -ge 259) {
                    $errCnt++; Write-ErrorLog "Target path too long ($($newDestPath.Length) chars): '$newDestPath'"; continue
                }
                $rp.TargetFolderName = if ($newTfn) { $newTfn } else { Get-LocText "LabelDirect" }
                $rp.DestDir = $newDestDir
                $rp.DestPath = $newDestPath
                if ($rp.SourceFile.FullName.Equals($rp.DestPath, [System.StringComparison]::OrdinalIgnoreCase)) {
                    $alreadyOkCnt++
                    continue
                }
            }

            $dk = $rp.DestPath.ToLowerInvariant(); $exDisk = Test-Path -LiteralPath $rp.DestPath; $exBatch = $planned.ContainsKey($dk)
            # Only files that really are in the target need a decision. Photos of this run that share a name
            # (from different subfolders) never replace each other, they simply get a number.
            if ($exDisk) { $dups.Add([PSCustomObject]@{ Item=$rp; SourceName=$rp.TargetFileName; TargetFolderName=$rp.TargetFolderName; InBatch=$exBatch }) }
            elseif ($exBatch) { $sameNameCnt++ }
            $planned[$dk] = $true
            $plan.Add($rp)
        }

        if ($plan.Count -eq 0) {
            [void](Show-AppMessage (Get-LocText "MsgNothingLeftAfterKeep") (Get-LocText "DoneTitle") "OK" "Information")
            $lblStatus.Text = (Get-LocText "StatusNothingToDo")
            return
        }

        $dupAct = "Rename"
        if ($dups.Count -gt 0) {
            $dupAct = Show-DuplicateDialog $form $dups
            if ($dupAct -eq "Cancel") { $lblStatus.Text = (Get-LocText "StatusCanceledUser"); return }
            $existingCnt = $dups.Count
            if ($dupAct -eq "Skip") {
                # Left out now, so the confirmation shows what will really be done
                foreach ($d in $dups) { [void]$plan.Remove($d.Item) }
                $skipDup = $dups.Count
                if ($plan.Count -eq 0) {
                    [void](Show-AppMessage (Get-LocText "MsgAllAlreadyInTarget") (Get-LocText "DoneTitle") "OK" "Information")
                    $lblStatus.Text = (Get-LocText "StatusNothingToDo")
                    return
                }
            } elseif ($dupAct -eq "Overwrite") {
                # The existing file is replaced once, further photos with the same name get a number
                $again = @($dups | Where-Object { $_.InBatch }).Count
                $existingCnt -= $again; $sameNameCnt += $again
            }
        }

        # --- Confirmation Before Execution ---
        $planByFolder = @{}
        foreach ($p in $plan) {
            $key = if ($isRenameOnly) { Get-LocText "PlanCatCurrentFolder" } elseif ($eachSubMode) { Get-LocText "PlanCatEachSubSuffix" $p.TargetFolderName } else { $p.TargetFolderName }
            if (-not $planByFolder.ContainsKey($key)) { $planByFolder[$key] = 0 }
            $planByFolder[$key]++
        }

        $modeActionText = if ($isRenameOnly) { Get-LocText "ModeExecRename" } elseif ($isMove) { Get-LocText "ModeExecMove" } else { Get-LocText "ModeExecCopy" }
        $actKey = if ($isRenameOnly) { "BtnDoRename" } elseif ($isMove) { "BtnDoMove" } else { "BtnDoCopy" }
        $actText = Get-LocText $actKey (Format-PhotoCount $plan.Count -Object)

        # Summary as formatted text: a big question on top, "label: value" rows with the value in bold,
        # the breakdown per folder with bold counts and warnings in orange.
        $rtf = New-Object System.Text.StringBuilder
        [void]$rtf.Append((Get-RtfHeader))
        $rowRtf = {
            param([string]$Line, [int]$Color = 5)
            $l = ($Line -replace '[\r\n]+', ' ').Trim()
            $ix = $l.IndexOf(':')
            if ($ix -gt 0 -and $ix -lt ($l.Length - 1)) {
                $lab = $l.Substring(0, $ix + 1); $val = $l.Substring($ix + 1).Trim()
                return "\pard\li240\ri240\sa90\tx3400\f0\fs21\cf3 " + (ConvertTo-RtfText $lab) + "\tab\cf$Color\b " + (ConvertTo-RtfText $val) + "\b0\par"
            }
            return "\pard\li240\ri240\sa90\f0\fs21\cf$Color\b " + (ConvertTo-RtfText $l) + "\b0\par"
        }
        [void]$rtf.Append("\pard\li240\ri240\sb160\sa60\f1\fs34\cf1\b " + (ConvertTo-RtfText ($actText + "?")) + "\b0\par")
        [void]$rtf.Append("\pard\li240\ri240\sa240\f0\fs19\cf3 " + (ConvertTo-RtfText ((Get-LocText "ConfirmIntro").Trim())) + "\par")
        $modeColor = if ($isMove -or $isRenameOnly) { 4 } else { 5 }
        [void]$rtf.Append((& $rowRtf (Get-LocText "ConfirmModeLine" $modeActionText) $modeColor))
        [void]$rtf.Append((& $rowRtf (Get-LocText "ConfirmSourceLine" (Format-ShortPath $sourceDir 58))))
        if ($isRenameOnly) {
            [void]$rtf.Append((& $rowRtf (Get-LocText "ConfirmTargetRename")))
        } elseif ($eachSubMode) {
            [void]$rtf.Append((& $rowRtf (Get-LocText "ConfirmTargetEachSub")))
        } else {
            [void]$rtf.Append((& $rowRtf (Get-LocText "ConfirmTargetLine" (Format-ShortPath $targetRoot 58))))
        }
        if ($useRatioPrefix -and (-not $isRenameOnly)) {
            [void]$rtf.Append((& $rowRtf (Get-LocText "ConfirmPrefixLine" (Format-RatioPrefix 1.6))))
        }
        [void]$rtf.Append((& $rowRtf (Get-LocText "ConfirmCountLine" $plan.Count)))

        [void]$rtf.Append("\pard\li240\ri240\sb200\sa80\f1\fs23\cf2\b " + (ConvertTo-RtfText ((Get-LocText "ConfirmBreakdown").Trim().TrimEnd(':'))) + "\b0\par")
        foreach ($k in ($planByFolder.Keys | Sort-Object)) {
            [void]$rtf.Append("\pard\li600\ri240\sa40\tx5400\f0\fs21\cf2\bullet\cf1  " + (ConvertTo-RtfText $k) + "\tab\cf5\b " + (ConvertTo-RtfText (Format-PhotoCount $planByFolder[$k])) + "\b0\par")
        }

        $notes = New-Object System.Collections.Generic.List[string]
        if ($alreadyOkCnt -gt 0) { [void]$notes.Add((& $rowRtf (Get-LocText "ConfirmAlreadyOk" $alreadyOkCnt) 1)) }
        if ($gapPhotos.Count -gt 0) { [void]$notes.Add((& $rowRtf (Get-LocText "ConfirmOutOfRules" $gapPhotos.Count) 4)) }
        $noDateCnt = if ($needDate) { @($plan | Where-Object { $_.NoDate }).Count } else { 0 }
        if ($noDateCnt -gt 0) { [void]$notes.Add((& $rowRtf (Get-LocText "ConfirmNoDate" $noDateCnt) 4)) }
        # Copies (and a move to another drive) need free space; videos fill a drive quickly
        if (-not $isRenameOnly) {
            $dstRoot = [System.IO.Path]::GetPathRoot($(if ($eachSubMode) { $sourceDir } else { $targetRoot }))
            if (-not $isMove -or $dstRoot -ne [System.IO.Path]::GetPathRoot($sourceDir)) {
                $needBytes = 0.0; foreach ($p in $plan) { $needBytes += $p.SourceFile.Length }
                $freeBytes = -1.0; try { $freeBytes = [double]([System.IO.DriveInfo]::new($dstRoot)).AvailableFreeSpace } catch {}
                if ($freeBytes -ge 0 -and $needBytes -gt $freeBytes) { [void]$notes.Add((& $rowRtf (Get-LocText "ConfirmNoSpace" (Format-FileSize $needBytes) (Format-FileSize $freeBytes)) 4)) }
            }
        }
        if ($dups.Count -gt 0) {
            $dupActText = switch ($dupAct) { "Skip" { Get-LocText "BtnDupSkip" } "Overwrite" { Get-LocText "BtnDupOverwrite" } default { Get-LocText "BtnDupRename" } }
            [void]$notes.Add((& $rowRtf (Get-LocText "ConfirmDuplicates" $existingCnt $dupActText) 4))
        }
        if ($sameNameCnt -gt 0) { [void]$notes.Add((& $rowRtf (Get-LocText "ConfirmSameNames" $sameNameCnt) 1)) }
        if ($isMove -or $isRenameOnly) { [void]$notes.Add("\pard\li240\ri240\sb80\sa60\f0\fs19\cf3 " + (ConvertTo-RtfText (Get-LocText "ConfirmCatalogNote")) + "\par") }
        if ($notes.Count -gt 0) {
            [void]$rtf.Append("\pard\sa120\par")
            foreach ($n in $notes) { [void]$rtf.Append($n) }
        }
        [void]$rtf.Append("}")

        $dlgConfirm = New-Object System.Windows.Forms.Form -Property @{
            Text=(Get-LocText "ConfirmTitle"); Size="760,560"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; ShowInTaskbar=$false; Font=(New-AppFont 9.75)
            BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
        }
        Set-DialogStyle $dlgConfirm

        $cw = $dlgConfirm.ClientSize.Width; $ch = $dlgConfirm.ClientSize.Height
        $pnlConfBorder = New-Object System.Windows.Forms.Panel -Property @{ Location="14,14"; Size=(New-Object System.Drawing.Size(($cw - 28), ($ch - 86))); BackColor=$script:Theme.CardBorder }
        $txtConfirm = New-Object System.Windows.Forms.RichTextBox -Property @{
            Location="15,15"; Size=(New-Object System.Drawing.Size(($cw - 30), ($ch - 88))); ReadOnly=$true; TabStop=$false; BorderStyle="None"; DetectUrls=$false
            BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary
        }
        $bFont = (New-AppFont 10.5 -Bold)
        $btnCancelExec = New-Object UiButton -Property @{ Text=(Get-LocText "BtnCancel"); Size="130,40"; Location=(New-Object System.Drawing.Point(($cw - 145), ($ch - 56))); FlatStyle="Flat"; DialogResult="Cancel"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary; Font=(New-AppFont 10.5) }
        $btnCancelExec.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
        $btnProceed = New-Object UiButton -Property @{ Text=$actText; Size="300,40"; Location=(New-Object System.Drawing.Point(($cw - 455), ($ch - 56))); FlatStyle="Flat"; DialogResult="OK"; AutoEllipsis=$true; BackColor=$script:Theme.Accent; ForeColor=$script:Theme.AccentText; Font=$bFont }
        $btnProceed.FlatAppearance.BorderSize = 0
        $dlgConfirm.Controls.AddRange(@($txtConfirm, $pnlConfBorder, $btnProceed, $btnCancelExec))
        $dlgConfirm.AcceptButton = $btnProceed; $dlgConfirm.CancelButton = $btnCancelExec
        $confirmRtf = $rtf.ToString()
        # Text set after showing (adding the box to the window would reset its formatting to the window font)
        $dlgConfirm.Add_Shown({ $txtConfirm.Rtf = $confirmRtf; Clear-DialogTextSelection $dlgConfirm $btnProceed })

        $confirmRes = $dlgConfirm.ShowDialog($form)
        $dlgConfirm.Dispose()
        if ($confirmRes -ne [System.Windows.Forms.DialogResult]::OK) {
            $lblStatus.Text = (Get-LocText "StatusCanceledBeforeExec")
            return
        }

        if ([string]::IsNullOrWhiteSpace($script:UndoPath)) { $script:UndoPath = $UndoPath }
        $createdDirs = New-Object System.Collections.Generic.List[string]
        $executedOps = New-Object System.Collections.Generic.List[object]
        $writtenThisRun = New-Object System.Collections.Generic.HashSet[string]([System.StringComparer]::OrdinalIgnoreCase)
        $actionTimestamp = (Get-Date).ToString("dd.MM.yyyy HH:mm:ss")
        $backupStamp = (Get-Date).ToString("yyyyMMdd_HHmmss")
        $undoMode = if ($isRenameOnly) { "Rename" } elseif ($isMove) { "Move" } else { "Copy" }

        # Undo history is saved during the run too (every 20 files), so even a crash or a closed
        # window leaves a usable history behind. Backups of the previous action are released first.
        $script:UndoPrevCleared = $false
        $saveUndo = {
            if ($executedOps.Count -eq 0 -and $createdDirs.Count -eq 0) { return $false }
            try {
                if (-not $script:UndoPrevCleared) { Clear-PreviousUndoBackups; $script:UndoPrevCleared = $true }
                $opsData = @($executedOps | ForEach-Object { [ordered]@{ Source=[string]$_.Source; Destination=[string]$_.Destination; Overwritten=[bool]$_.Overwritten; BackupPath=[string]$_.BackupPath; DestSize=[long]$_.DestSize; DestTicks=[long]$_.DestTicks } })
                $undoObj = [ordered]@{
                    Timestamp      = [string]$actionTimestamp
                    Mode           = $undoMode
                    SourceDir      = [string]$sourceDir
                    TargetRoot     = [string]$targetRoot
                    CreatedFolders = @($createdDirs | ForEach-Object { [string]$_ })
                    Operations     = $opsData
                }
                Write-TextFileAtomic ([string]$script:UndoPath) ($undoObj | ConvertTo-Json -Depth 5)
                return $true
            } catch {
                Write-ErrorLog "Failed to save Undo history to '$($script:UndoPath)': $($_.Exception.Message)"
                return $false
            }
        }

        $progressBar.Maximum = [Math]::Max(1, $plan.Count); $progressBar.Value = 0
        $counts = @{}; $procCnt = 0; $renDup = 0; $overwrittenCnt = 0
        $isMoveOrRename = ($isMove -or $isRenameOnly)
        $progVerb = if ($isRenameOnly) { Get-LocText "ProgRenaming" } elseif ($isMove) { Get-LocText "ProgMoving" } else { Get-LocText "ProgCopying" }
        $swExec = [System.Diagnostics.Stopwatch]::StartNew()

        # Copies or moves one file; with $Overwrite the replaced file is not destroyed: it is moved into a hidden
        # backup folder next to it (same drive = instant), Undo puts it back, the next action sends it to the Recycle Bin.
        $transfer = {
            param([string]$From, [string]$To, [bool]$Overwrite)
            $backupPath = ""
            if ($Overwrite) {
                $bRoot = Join-Path ([System.IO.Path]::GetDirectoryName($To)) $BackupDirName
                $bDir = Join-Path $bRoot $backupStamp
                if (-not [System.IO.Directory]::Exists($bRoot)) {
                    $bInfo = [System.IO.Directory]::CreateDirectory($bRoot)
                    $bInfo.Attributes = $bInfo.Attributes -bor [System.IO.FileAttributes]::Hidden
                }
                if (-not [System.IO.Directory]::Exists($bDir)) { [void][System.IO.Directory]::CreateDirectory($bDir) }
                $backupPath = Get-UniqueFilePath (Join-Path $bDir ([System.IO.Path]::GetFileName($To)))
                [System.IO.File]::Move($To, $backupPath)
            }
            try {
                Invoke-FileTransfer $From $To $isMoveOrRename
            } catch {
                # Put the original back if the new file could not take its place
                if ($backupPath -and (Test-Path -LiteralPath $backupPath) -and -not (Test-Path -LiteralPath $To)) {
                    try { [System.IO.File]::Move($backupPath, $To); Remove-EmptyBackupDirs $backupPath } catch {}
                }
                throw
            }
            $destInfo = [System.IO.FileInfo]::new($To)
            [void]$executedOps.Add([PSCustomObject]@{
                Source=$From; Destination=$To; Overwritten=$Overwrite; BackupPath=$backupPath
                DestSize=$destInfo.Length; DestTicks=$destInfo.LastWriteTimeUtc.Ticks
            })
            [void]$writtenThisRun.Add($To)
        }

        # The time left is estimated from the amount of data: one video can be as big as hundreds of photos
        $kbTotal = 0; foreach ($p in $plan) { $kbTotal += [int]($p.SourceFile.Length / 1KB) + 1 }
        $kbDone = 0; $sizes = @($plan | ForEach-Object { [int]($_.SourceFile.Length / 1KB) + 1 })
        $sidecarCnt = 0
        for ($idx = 0; $idx -lt $plan.Count; $idx++) {
            [System.Windows.Forms.Application]::DoEvents()
            if ($script:CancelRequested) { break }
            $it = $plan[$idx]
            $lblStatus.Text = "$progVerb ($($idx+1) / $($plan.Count))$(Format-Eta $swExec $kbDone $kbTotal): $($it.SourceFile.Name)"
            if ($sizes[$idx] -ge 100MB / 1KB) { $lblStatus.Text += " (" + (Format-FileSize ($sizes[$idx] * 1KB)) + ")" }
            $kbDone += $sizes[$idx]
            $progressBar.Value = $idx + 1

            $finalDest = $it.DestPath
            $doOverwrite = $false
            if (Test-Path -LiteralPath $finalDest) {
                # A file written earlier in this same run is never overwritten or a reason to skip (two photos
                # with the same name are two photos) - the next one always gets a unique name instead.
                if ($dupAct -eq "Skip" -and -not $writtenThisRun.Contains($finalDest)) { $skipDup++; continue }
                if ($dupAct -eq "Rename" -or $writtenThisRun.Contains($finalDest)) { $finalDest = Get-UniqueFilePath $finalDest; $renDup++ }
                else { $doOverwrite = $true }
            }

            try {
                $sidecars = @(Get-SidecarFiles $it.SourceFile)   # found before the photo moves away
                if (-not $eachSubMode -and (-not $isRenameOnly)) { New-DirectoryTracked $targetRoot $createdDirs }
                New-DirectoryTracked $it.DestDir $createdDirs
                & $transfer $it.SourceFile.FullName $finalDest $doOverwrite

                # Edits saved next to the photo (.xmp) go with it under the same name
                foreach ($sc in $sidecars) {
                    $scDest = if ($sc.FullName) { $finalDest + $sc.Ext } else { [System.IO.Path]::ChangeExtension($finalDest, $null).TrimEnd('.') + $sc.Ext }
                    try {
                        $scOver = $false
                        if (Test-Path -LiteralPath $scDest) {
                            if ($dupAct -eq "Overwrite" -and -not $writtenThisRun.Contains($scDest)) { $scOver = $true } else { $scDest = Get-UniqueFilePath $scDest }
                        }
                        & $transfer $sc.Path $scDest $scOver
                        $sidecarCnt++
                    } catch { $errCnt++; Write-ErrorLog "Sidecar error '$($sc.Path)' -> '$scDest': $($_.Exception.Message)" }
                }
                $procCnt++
                if ($doOverwrite) { $overwrittenCnt++ }
                if (($executedOps.Count % 20) -eq 0) { [void](& $saveUndo) }

                $cntKey = if ($isRenameOnly) { Get-LocText "CountKeyRenamed" } elseif ($eachSubMode) { Get-LocText "CountKeyInSubfolders" $it.TargetFolderName } else { $it.TargetFolderName }
                if (-not $counts.ContainsKey($cntKey)) { $counts[$cntKey]=0 }; $counts[$cntKey]++
            } catch { $errCnt++; Write-ErrorLog "Processing error '$($it.SourceFile.FullName)' -> '$finalDest': $($_.Exception.Message)" }
        }

        $undoSaved = $false
        if ($executedOps.Count -gt 0 -or $createdDirs.Count -gt 0) {
            $undoSaved = & $saveUndo
            if (-not $undoSaved) { $errCnt++ }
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
        if ($sidecarCnt -gt 0)      { [void]$sb.AppendLine((Get-LocText "SumSidecars" $sidecarCnt)) }
        if ($skipDup -gt 0)         { [void]$sb.AppendLine((Get-LocText "SumSkippedDup" $skipDup)) }
        if ($skippedSquareCnt -gt 0){ [void]$sb.AppendLine((Get-LocText "SumSkippedSquares" $skippedSquareCnt)) }
        if ($renDup -gt 0)          { [void]$sb.AppendLine((Get-LocText "SumRenamedDup" $renDup)) }
        if ($overwrittenCnt -gt 0)  { [void]$sb.AppendLine((Get-LocText "SumOverwrittenBackup" $overwrittenCnt)) }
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
            foreach ($gp in $gapPhotos) { [void]$sb.AppendLine((Get-LocText "SumOutOfRulesItem" $gp.Name $gp.Dim (Format-Decimal $gp.Ratio "0.00"))) }
        }
        if ($overlapPhotos.Count -gt 0) {
            [void]$sb.AppendLine((Get-LocText "SumOverlapsHdr" $overlapPhotos.Count))
            foreach ($op in $overlapPhotos) { [void]$sb.AppendLine((Get-LocText "SumOverlapsItem" $op.Name $op.Dim (Format-Decimal $op.Ratio "0.00") $op.Rules $op.DestFolder)) }
        }
        if ($undoSaved) { [void]$sb.AppendLine((Get-LocText "SumUndoSaved")) }
        if ($errCnt -gt 0) { [void]$sb.AppendLine((Get-LocText "SumErrorsLogged" $errCnt)) }

        $lblStatus.Text = (Get-LocText "StatusFinal" $procCnt $gapPhotos.Count $overlapPhotos.Count $errCnt)
        $sumTitle = if ($isRenameOnly -and $errCnt -eq 0) { Get-LocText "SumTitleRenameOk" } else { "" }
        Show-SummaryDialog $form $sb.ToString() $errCnt $hasRunAnom $sumTitle
    } finally {
        Set-RunningUI $false
        # Files moved: count again (quietly, the result stays in the status line)
        Invoke-ScanFolderTypes -Quiet
    }
})
