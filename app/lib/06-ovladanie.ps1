# Photo Ratio Sorter - Paths, folder scan, rules panel, settings file, second-start handover, button events
# Loaded by PhotoRatioSorter.ps1 (dot-sourced, shares its variables). Do not run on its own.

# ==============================================================================
# Path Management & Background Async Folder Scanning with Spinner Animation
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

function Set-PathBoxDisplay([string]$FullPath, [bool]$IsSource) {
    $clean = if ($null -eq $FullPath) { "" } else { $FullPath.Trim() }
    $script:IsFormattingPath = $true
    try {
        if ($IsSource) {
            $script:SourcePathFull = $clean
            $txtSource.Text = if ($txtSource.Focused) { $clean } else { Format-ShortPath $clean 66 }
            $toolTip.SetToolTip($txtSource, $clean)
        } else {
            $script:TargetPathFull = $clean
            $txtTarget.Text = if ($txtTarget.Focused) { $clean } else { Format-ShortPath $clean 50 }
            $toolTip.SetToolTip($txtTarget, $clean)
        }
    } finally { $script:IsFormattingPath = $false }
}

function Update-UndoButton {
    if ([string]::IsNullOrWhiteSpace($script:UndoPath)) { $script:UndoPath = $UndoPath }
    $hasUndo = $false
    if (Test-Path -LiteralPath $script:UndoPath) {
        try {
            $rawUndo = Get-Content -LiteralPath $script:UndoPath -Raw -Encoding UTF8
            if (-not [string]::IsNullOrWhiteSpace($rawUndo)) {
                $u = $rawUndo | ConvertFrom-Json
                $opsCnt = if ($null -ne $u.Operations) { @($u.Operations).Count } else { 0 }
                $dirCnt = if ($null -ne $u.CreatedFolders) { @($u.CreatedFolders).Count } else { 0 }
                if ($null -ne $u -and ($opsCnt -gt 0 -or $dirCnt -gt 0)) { $hasUndo = $true }
            }
        } catch {
            Write-ErrorLog "Failed to read Undo history ('$($script:UndoPath)'): $($_.Exception.Message)"
        }
    }
    $btnUndo.Enabled = ($hasUndo -and (-not $script:IsRunning))
}

function Update-RenameButtonState {
    if ($script:IsRunning -or $rdoRenameOnly.Checked -or ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked) -or $rdoDestEachSub.Checked) {
        $btnRenameFolder.Enabled = $false
        return
    }
    if ($null -eq $lstFolders.SelectedItem) {
        $btnRenameFolder.Enabled = $false
        $toolTip.SetToolTip($btnRenameFolder, (Get-LocText "TipSelectFolderFirst"))
        return
    }
    $selName = $lstFolders.SelectedItem.Name
    $tRoot = Get-CurrentTargetPath
    if (-not [string]::IsNullOrWhiteSpace($tRoot) -and (-not $rdoDestEachSub.Checked) -and [System.IO.Directory]::Exists((Join-Path $tRoot $selName))) {
        $btnRenameFolder.Enabled = $false
        $toolTip.SetToolTip($btnRenameFolder, (Get-LocText "TipExistingFolderNoRename"))
        return
    }
    $btnRenameFolder.Enabled = $true
    $toolTip.SetToolTip($btnRenameFolder, (Get-LocText "TipRenamePlannedFolder"))
}

function Get-SkipTargetPaths([string]$TargetRoot) {
    if ($rdoRenameOnly.Checked) { return @() }
    if ([string]::IsNullOrWhiteSpace($TargetRoot)) { return @() }
    if ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked) {
        return @(($TargetRoot.TrimEnd('\') + '\').ToLowerInvariant())
    }
    $activeRules = @($script:Rules | Where-Object { $_.Active })
    if ($activeRules.Count -eq 0) { return @() }
    if ($rdoDestEachSub.Checked) {
        return @($activeRules | ForEach-Object { $_.TargetFolder.Trim().ToLowerInvariant() } | Select-Object -Unique)
    }
    return @($activeRules | ForEach-Object { ((Join-Path $TargetRoot $_.TargetFolder.Trim()).TrimEnd('\') + '\').ToLowerInvariant() } | Select-Object -Unique)
}

$scanAnimTimer = New-Object System.Windows.Forms.Timer -Property @{ Interval = 120 }
$scanAnimTimer.Add_Tick({
    if ($null -ne $script:ScanAsyncResult) {
        $script:ScanSpinnerIdx = ($script:ScanSpinnerIdx + 1) % $script:SpinnerChars.Count
        $icon = $script:SpinnerChars[$script:ScanSpinnerIdx]
        $lblStatus.Text = (Get-LocText "ScanSpinnerTick" $icon)

        if ($script:ScanAsyncResult.IsCompleted) {
            $scanAnimTimer.Stop()
            $progressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Continuous
            $progressBar.Value = 0

            $results = $null
            try {
                $results = $script:ScanPowerShell.EndInvoke($script:ScanAsyncResult)
            } catch {
                Write-ErrorLog "Async scan error: $($_.Exception.Message)"
            } finally {
                $script:ScanPowerShell.Dispose()
                $script:ScanPowerShell = $null
                $script:ScanAsyncResult = $null
            }

            $flpFileTypes.Controls.Clear()
            $script:TypeCheckBoxes = @()

            if ($null -ne $results -and $results.Count -gt 0) {
                $extCounts = $results[0]
                $total = 0
                foreach ($ext in ($extCounts.Keys | Sort-Object)) {
                    $cnt = $extCounts[$ext]; $total += $cnt
                    $isChk = (-not $script:UncheckedExtensions.Contains($ext))
                    $cb = New-Object System.Windows.Forms.CheckBox -Property @{
                        Text="$ext ($cnt)"; Checked=$isChk; AutoSize=$true; Tag=$ext; Margin="6,3,10,3"
                        ForeColor=$script:Theme.TextPrimary
                    }
                    $cb.Add_CheckedChanged({
                        $eTag = [string]$this.Tag
                        if ($this.Checked) { [void]$script:UncheckedExtensions.Remove($eTag) }
                        else { [void]$script:UncheckedExtensions.Add($eTag) }
                        Request-DelayedSaveConfig
                    })
                    $flpFileTypes.Controls.Add($cb)
                    $script:TypeCheckBoxes += $cb
                }
                $lblStatus.Text = (Get-LocText "ScanDoneSummary" $total $extCounts.Count)
            } else {
                $lbl = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "ScanEmptyFlp"); AutoSize=$true; ForeColor=$script:Theme.TextSecondary; Margin="6,6,6,6" }
                $flpFileTypes.Controls.Add($lbl)
                $lblStatus.Text = (Get-LocText "ScanEmptyStatus")
            }
            if (-not $script:IsRunning) { $btnAction.Enabled = $true }
            # Start was clicked while the file list was outdated: continue automatically after the fresh scan
            if ($script:StartAfterScan -and (-not $script:IsRunning)) {
                $script:StartAfterScan = $false
                $btnAction.PerformClick()
            }
        }
    }
})

function Invoke-ScanFolderTypes {
    $script:StartAfterScan = $false
    if ($null -ne $script:ScanPowerShell) {
        try { $script:ScanPowerShell.Stop() } catch {}
        try { $script:ScanPowerShell.Dispose() } catch {}
        $script:ScanPowerShell = $null
        $script:ScanAsyncResult = $null
    }

    $src = Get-CurrentSourcePath
    $isRenOnly = $rdoRenameOnly.Checked
    $eachSub = ($rdoDestEachSub.Checked -and (-not $isRenOnly))
    $incSub = ($chkSubfolders.Checked -or $eachSub)
    $script:LastScannedKey = "$src|$incSub|$eachSub|$isRenOnly"

    foreach ($oldCb in $script:TypeCheckBoxes) {
        $oldExt = [string]$oldCb.Tag
        if ($oldCb.Checked) { [void]$script:UncheckedExtensions.Remove($oldExt) }
        else { [void]$script:UncheckedExtensions.Add($oldExt) }
    }
    $flpFileTypes.Controls.Clear()
    $script:TypeCheckBoxes = @()

    if ([string]::IsNullOrWhiteSpace($src) -or (-not (Test-Path -LiteralPath $src -PathType Container))) {
        $lbl = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "ScanInvalidPathFlp"); AutoSize=$true; ForeColor=$script:Theme.TextSecondary; Margin="6,6,6,6" }
        $flpFileTypes.Controls.Add($lbl)
        $lblStatus.Text = (Get-LocText "StatusReady")
        return
    }

    $lblSpin = New-Object System.Windows.Forms.Label -Property @{ Text=(Get-LocText "ScanStartFlp"); AutoSize=$true; ForeColor=$script:Theme.TextSecondary; Margin="6,6,6,6" }
    $flpFileTypes.Controls.Add($lblSpin)

    $progressBar.Style = [System.Windows.Forms.ProgressBarStyle]::Marquee
    $progressBar.MarqueeAnimationSpeed = 30
    $btnAction.Enabled = $false

    $targetRoot = Get-CurrentTargetPath
    $skipPaths = Get-SkipTargetPaths $targetRoot
    $supportedExts = $SupportedExtensions

    $script:ScanPowerShell = [powershell]::Create()
    $null = $script:ScanPowerShell.AddScript({
        param($sDir, $searchSub, $skips, $validExts, $eachSubMode, $backupName)
        $counts = @{}
        try {
            $opt = if ($searchSub) { [System.IO.SearchOption]::AllDirectories } else { [System.IO.SearchOption]::TopDirectoryOnly }
            $files = [System.IO.Directory]::EnumerateFiles($sDir, "*.*", $opt)
            foreach ($filePath in $files) {
                $ext = [System.IO.Path]::GetExtension($filePath).ToLowerInvariant()
                if ($validExts -contains $ext) {
                    if ($searchSub -and $filePath.IndexOf("\$backupName\", [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { continue }
                    if ($searchSub -and $skips.Count -gt 0) {
                        $pDir = [System.IO.Path]::GetDirectoryName($filePath)
                        if ($eachSubMode) {
                            $parentLeaf = [System.IO.Path]::GetFileName($pDir).ToLowerInvariant()
                            if ($skips -contains $parentLeaf) { continue }
                        } else {
                            $dirNorm = ($pDir.TrimEnd('\') + '\').ToLowerInvariant()
                            $skipIt = $false
                            foreach ($sp in $skips) { if ($dirNorm.StartsWith($sp)) { $skipIt = $true; break } }
                            if ($skipIt) { continue }
                        }
                    }
                    if (-not $counts.ContainsKey($ext)) { $counts[$ext] = 0 }
                    $counts[$ext]++
                }
            }
        } catch {}
        return $counts
    }).AddArgument($src).AddArgument($incSub).AddArgument($skipPaths).AddArgument($supportedExts).AddArgument($eachSub).AddArgument($BackupDirName)

    $script:ScanAsyncResult = $script:ScanPowerShell.BeginInvoke()
    $scanAnimTimer.Start()
}

function Update-AnomalyBanner {
    $limTxt = if ($script:MaxCheckedRatio -ge 999.0) { "∞" } else { Format-Num $script:MaxCheckedRatio }
    $allRule = $script:Rules | Where-Object { $_.Active -and (Test-IsAllRatiosRule $_) } | Select-Object -First 1

    $activeFilterText = ""
    if ($null -ne $allRule) {
        $activeFilterText = (Get-LocText "FilterAllActive")
    } else {
        $activeRatioRules = @($script:Rules | Where-Object { $_.Active -and (-not (Test-IsAllRatiosRule $_)) })
        if ($activeRatioRules.Count -eq 0) {
            $activeFilterText = (Get-LocText "FilterNoneActive")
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
            for ($i = 0; $i -lt ($pts.Count - 1); $i++) {
                $pA = $pts[$i]; $pB = $pts[$i + 1]
                $mid = if ($pB -ge 999.0) { $pA + 1.0 } else { ($pA + $pB) / 2.0 }
                $covered = @($activeRatioRules | Where-Object { Test-RuleMatch $_ $mid -IgnoreActive }).Count -gt 0
                if ($covered) {
                    if ($null -eq $spanStart) { $spanStart = $pA }
                    if ($i -eq ($pts.Count - 2)) {
                        $sTxt = if ($spanStart -le 1.0) { "$wFrom 1.00" } else { "$wFrom $(Format-Num $spanStart)" }
                        $spans.Add("$sTxt $wTo ∞")
                    }
                } else {
                    if ($null -ne $spanStart) {
                        $sTxt = if ($spanStart -le 1.0) { "$wFrom 1.00" } else { "$wFrom $(Format-Num $spanStart)" }
                        $spans.Add("$sTxt $wTo $(Format-Num $pA)")
                        $spanStart = $null
                    }
                }
            }

            $topDisplay = if ($script:MaxCheckedRatio -ge 999.0) { "∞" } else { Format-Num $script:MaxCheckedRatio }
            $formattedSpans = @($spans | ForEach-Object { $_ -replace ([regex]::Escape("$wTo ∞")), "$wTo $topDisplay" })

            if ($formattedSpans.Count -eq 1 -and $formattedSpans[0] -eq "$wFrom 1.00 $wTo $topDisplay") {
                $activeFilterText = (Get-LocText "FilterFullCoverage" $topDisplay)
            } elseif ($formattedSpans.Count -gt 0) {
                $activeFilterText = (Get-LocText "FilterSpansPrefix") + ($formattedSpans -join "  $(Get-LocText 'CondAnd')  ")
            } else {
                $activeFilterText = (Get-LocText "FilterExactOnly")
            }
        }
    }
    $toolTip.SetToolTip($lblFilterStatusBanner, $activeFilterText)
    if ($activeFilterText.Length -gt 135) { $activeFilterText = $activeFilterText.Substring(0, 132) + "..." }
    $lblFilterStatusBanner.Text = $activeFilterText

    $anom = Get-RangeAnomalies $script:Rules
    if ($anom.HasAnomalies) {
        $parts = @(); $detail = New-Object System.Text.StringBuilder
        [void]$detail.AppendLine((Get-LocText "AnomalyDetailHdr" $limTxt))
        if ($anom.Gaps.Count -gt 0) {
            $gTxt = ($anom.Gaps | ForEach-Object { $_.Text }) -join "; "
            $parts += (Get-LocText "AnomalyGapTag" $gTxt)
            foreach ($g in $anom.Gaps) { [void]$detail.AppendLine("  • " + (Get-LocText "AnomalyGapTag" $g.Text)) }
        }
        if ($anom.Overlaps.Count -gt 0) {
            $oTxt = ($anom.Overlaps | ForEach-Object { $_.Text }) -join "; "
            $parts += (Get-LocText "AnomalyOverlapTag" $oTxt)
            foreach ($o in $anom.Overlaps) { [void]$detail.AppendLine("  • " + (Get-LocText "AnomalyOverlapTag" $o.Text)) }
        }
        $script:LastAnomaliesText = $detail.ToString()
        $bannerText = (Get-LocText "AnomalyBannerPrefix") + ($parts -join "   |   ")
        if ($bannerText.Length -gt 132) { $bannerText = $bannerText.Substring(0, 129) + (Get-LocText "AnomalyBannerMore") }
        $lblAnomalyBanner.Text = $bannerText
        $toolTip.SetToolTip($lblAnomalyBanner, $script:LastAnomaliesText)

        $lblAnomalyBanner.Visible = $true
        $lblAnomalyBanner.Location = New-Object System.Drawing.Point(10, 288)
        $lblAnomalyBanner.Size = New-Object System.Drawing.Size(933, 20)
        $lblFilterStatusBanner.Location = New-Object System.Drawing.Point(10, 310)
        $lblFilterStatusBanner.Size = New-Object System.Drawing.Size(933, 20)
    } else {
        $script:LastAnomaliesText = ""
        $lblAnomalyBanner.Visible = $false
        $lblFilterStatusBanner.Location = New-Object System.Drawing.Point(10, 290)
        $lblFilterStatusBanner.Size = New-Object System.Drawing.Size(933, 32)
    }
}

function Test-ContextMenuInstalled { return ((Test-Path $RegDirKey) -or (Test-Path $RegBgKey)) }

# Right-click entries start the app through the .vbs launcher (wscript), so no console window flashes
function Get-ContextMenuCommand([string]$Placeholder) { return "wscript.exe `"$LauncherPath`" `"$Placeholder`"" }

function Install-ContextMenu {
    $ctxLbl = Get-LocText "ContextMenuLabel"
    New-Item -Path $RegDirKey -Value $ctxLbl -Force | Out-Null; New-Item -Path "$RegDirKey\command" -Value (Get-ContextMenuCommand "%1") -Force | Out-Null
    New-Item -Path $RegBgKey  -Value $ctxLbl -Force | Out-Null; New-Item -Path "$RegBgKey\command" -Value (Get-ContextMenuCommand "%V") -Force | Out-Null
    if (Test-Path -LiteralPath $IconPath) { Set-ItemProperty -Path $RegDirKey -Name "Icon" -Value $IconPath; Set-ItemProperty -Path $RegBgKey -Name "Icon" -Value $IconPath }
}

# If the right-click entry exists but points to an old location/command (app moved, older version), fix it silently
function Repair-ContextMenu {
    if (-not (Test-ContextMenuInstalled)) { return }
    try {
        $curCmd  = (Get-Item -LiteralPath "$RegDirKey\command" -ErrorAction Stop).GetValue("")
        $curIcon = (Get-Item -LiteralPath $RegDirKey -ErrorAction Stop).GetValue("Icon")
        if ($curCmd -ne (Get-ContextMenuCommand "%1") -or $curIcon -ne $IconPath) { Install-ContextMenu }
    } catch {
        try { Install-ContextMenu } catch { Write-ErrorLog "Context menu repair failed: $($_.Exception.Message)" }
    }
}

function Update-ContextMenuButton {
    if (Test-ContextMenuInstalled) { $btnContext.Text = (Get-LocText "BtnRemoveContext") }
    else { $btnContext.Text = (Get-LocText "BtnAddContext") }
}

function Update-TargetPathUI {
    $isRen = $rdoRenameOnly.Checked
    if ($isRen) {
        $script:IsFormattingPath = $true
        try {
            $txtTarget.Text = (Get-LocText "TargetRenameOnlyDisplay")
            $toolTip.SetToolTip($txtTarget, (Get-LocText "TargetRenameOnlyTip"))
        } finally { $script:IsFormattingPath = $false }

        $pnlTargetModeGroup.Enabled = $false
        $lblTargetMode.ForeColor = $script:Theme.TextSecondary
        $txtTarget.Enabled = $false
        $btnBrowseTarget.Enabled = $false
        $chkNoSubfolders.Enabled = $false
        $chkSubfolders.Enabled = (-not $script:IsRunning)
        $lblTarget.ForeColor = $script:Theme.TextSecondary
        $pnlCard2.Enabled = $false

        $script:IsUpdatingUI = $true
        try {
            $chkPrefixRatio.Checked = $true
            $chkPrefixRatio.Enabled = $false
        } finally { $script:IsUpdatingUI = $false }
    } else {
        $pnlTargetModeGroup.Enabled = (-not $script:IsRunning)
        $lblTargetMode.ForeColor = $script:Theme.TextPrimary
        $pnlCard2.Enabled = (-not $script:IsRunning)

        $script:IsUpdatingUI = $true
        try {
            $chkPrefixRatio.Checked = $script:UserPrefixRatioChecked
            $chkPrefixRatio.Enabled = (-not $script:IsRunning)
        } finally { $script:IsUpdatingUI = $false }

        if ($rdoDestWork.Checked) {
            Set-PathBoxDisplay (Get-CurrentSourcePath) $false
            $txtTarget.Enabled = $false
            $btnBrowseTarget.Enabled = $false
            $chkNoSubfolders.Checked = $false
            $chkNoSubfolders.Enabled = $false
            $chkSubfolders.Enabled = (-not $script:IsRunning)
            $lblTarget.ForeColor = $script:Theme.TextSecondary
        } elseif ($rdoDestEachSub.Checked) {
            Set-PathBoxDisplay (Get-LocText "TargetEachSubDisplay") $false
            $txtTarget.Enabled = $false
            $btnBrowseTarget.Enabled = $false
            $chkNoSubfolders.Checked = $false
            $chkNoSubfolders.Enabled = $false
            $chkSubfolders.Checked = $true
            $chkSubfolders.Enabled = $false
            $lblTarget.ForeColor = $script:Theme.TextSecondary
        } else {
            Set-PathBoxDisplay $script:TargetPathFull $false
            $txtTarget.Enabled = (-not $script:IsRunning)
            $btnBrowseTarget.Enabled = (-not $script:IsRunning)
            $chkNoSubfolders.Enabled = (-not $script:IsRunning)
            $chkSubfolders.Enabled = (-not $script:IsRunning)
            $lblTarget.ForeColor = $script:Theme.TextPrimary
        }
    }

    if (-not $script:IsRunning) {
        $btnAction.Text = if ($isRen) { Get-LocText "BtnStartRename" } else { Get-LocText "BtnStartSort" }
    }
}

function Refresh-FolderUI {
    if ($script:IsUpdatingUI) { return }
    $script:IsUpdatingUI = $true
    try {
        $activeAllRule = $script:Rules | Where-Object { $_.Active -and (Test-IsAllRatiosRule $_) } | Select-Object -First 1

        foreach ($dr in (Get-DefaultRules)) {
            if (-not ($script:FolderPool | Where-Object { $_.Equals($dr.TargetFolder, [System.StringComparison]::OrdinalIgnoreCase) })) {
                [void]$script:FolderPool.Add($dr.TargetFolder)
            }
        }

        $noSubMode = ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked)
        $usage = @{}
        if (-not $noSubMode) {
            foreach ($r in $script:Rules) { if ($r.Active -and (-not [string]::IsNullOrWhiteSpace($r.TargetFolder))) { if (-not $usage.ContainsKey($r.TargetFolder)) { $usage[$r.TargetFolder]=0 }; $usage[$r.TargetFolder]++ } }
        }

        $prevSel = if ($null -ne $lstFolders.SelectedItem) { $lstFolders.SelectedItem.Name } else { $null }
        $lstFolders.Items.Clear(); $newIdx = -1; $visIdx = 0

        if ($noSubMode) {
            $tShow = Get-CurrentTargetPath
            if (-not [string]::IsNullOrWhiteSpace($tShow)) {
                $actCount = @($script:Rules | Where-Object { $_.Active }).Count
                [void]$lstFolders.Items.Add([PSCustomObject]@{ Name=(Format-ShortPath $tShow 36); Count=$actCount })
                $lstFolders.SelectedIndex = 0
            }
        } else {
            for ($i = 0; $i -lt $script:FolderPool.Count; $i++) {
                $fn = $script:FolderPool[$i]; $cnt = if ($usage.ContainsKey($fn)) { $usage[$fn] } else { 0 }
                if ($cnt -eq 0) { continue }
                [void]$lstFolders.Items.Add([PSCustomObject]@{ Name=$fn; Count=$cnt })
                if ($fn -eq $prevSel) { $newIdx = $visIdx }
                $visIdx++
            }
            if ($newIdx -ge 0) { $lstFolders.SelectedIndex = $newIdx }
        }

        foreach ($rowUI in $script:RuleRows) {
            $rule = $rowUI.Rule
            if ($null -ne $activeAllRule -and $rule -ne $activeAllRule) {
                $rule.Active = $false; $rowUI.ChkActive.Checked = $false; $rowUI.ChkActive.Enabled = $false
            } else {
                $rowUI.ChkActive.Enabled = $true; $rowUI.ChkActive.Checked = $rule.Active
            }

            $rowUI.CmbFolder.Items.Clear()
            foreach ($fn in $script:FolderPool) { [void]$rowUI.CmbFolder.Items.Add($fn) }
            $idx = $script:FolderPool.IndexOf($rule.TargetFolder)
            if ($idx -lt 0 -and $script:FolderPool.Count -gt 0) { $idx = 0; $rule.TargetFolder = $script:FolderPool[0] }
            if ($idx -ge 0) { $rowUI.CmbFolder.SelectedIndex = $idx }

            $rowUI.LblIndicator.BorderStyle = "None"
            $rowUI.LblIndicator.BackColor = [System.Drawing.Color]::Transparent
            if (-not $rule.Active) {
                $rowUI.CmbFolder.Enabled=$false
                $rowUI.LblIndicator.Text=$(if($null -ne $activeAllRule){ Get-LocText "RuleStatusBlocked" }else{ Get-LocText "RuleStatusDisabled" })
                $rowUI.LblIndicator.ForeColor=$script:Theme.TextSecondary
            } elseif ($noSubMode) {
                $rowUI.CmbFolder.Enabled=$false; $rowUI.LblIndicator.Text=(Get-LocText "RuleStatusDirect")
                $rowUI.LblIndicator.ForeColor=$script:Theme.Accent
            } else {
                $rowUI.CmbFolder.Enabled=$true; $cnt = if ($usage.ContainsKey($rule.TargetFolder)) { $usage[$rule.TargetFolder] } else { 1 }
                if (Test-IsAllRatiosRule $rule) {
                    $rowUI.LblIndicator.Text=(Get-LocText "RuleStatusAll"); $rowUI.LblIndicator.ForeColor=$script:Theme.Accent
                } elseif ($cnt -gt 1) {
                    $rowUI.LblIndicator.Text=(Get-LocText "RuleStatusMerged" $cnt); $rowUI.LblIndicator.ForeColor=$script:Theme.MergedText
                } else {
                    $rowUI.LblIndicator.Text=(Get-LocText "RuleStatusCustom"); $rowUI.LblIndicator.ForeColor=$script:Theme.FilterBarText
                }
            }
        }
        Update-AnomalyBanner
        Update-RenameButtonState
    } finally { $script:IsUpdatingUI = $false }
}

function Rebuild-RulesPanel {
    Sort-RulesList $script:Rules
    $pnlRules.SuspendLayout()
    try {
        while ($pnlRules.Controls.Count -gt 0) { $c=$pnlRules.Controls[0]; $pnlRules.Controls.RemoveAt(0); $c.Dispose() }
        $script:RuleRows = @()
        $editIcon = [string][char]0x270E

        for ($i = 0; $i -lt $script:Rules.Count; $i++) {
            $rule = $script:Rules[$i]; $y = 6 + ($i * 36)
            $chk = New-Object System.Windows.Forms.CheckBox -Property @{ Location="6,$($y+2)"; Size="20,22"; Checked=$rule.Active; Tag=$rule; ForeColor=$script:Theme.TextPrimary }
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

            $disp = "$(if($rule.IsCustom){'* '}else{''})$($rule.Name) ($(Format-RuleCondition $rule))"
            $lbl = New-Object System.Windows.Forms.Label -Property @{ Text=$disp; Location="28,$($y+4)"; Size="246,22"; ForeColor=$script:Theme.TextPrimary }
            if ($rule.IsCustom) { $lbl.ForeColor=$script:Theme.Accent; $lbl.Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold) }
            $toolTip.SetToolTip($lbl, $disp)

            $cmb = New-Object System.Windows.Forms.ComboBox -Property @{ FlatStyle="Flat";
                Location="278,$($y+1)"; Size="156,24"; DropDownStyle="DropDownList"; Tag=$rule
                BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary
            }
            $cmb.Add_SelectedIndexChanged({ if (-not $script:IsUpdatingUI -and $null -ne $this.SelectedItem) { $this.Tag.TargetFolder=[string]$this.SelectedItem; Refresh-FolderUI; Request-DelayedSaveConfig } })
            
            $ind = New-Object System.Windows.Forms.Label -Property @{
                Location="440,$($y+2)"; Size="88,22"; TextAlign="MiddleCenter"; Font=New-Object System.Drawing.Font("Segoe UI",8.5,[System.Drawing.FontStyle]::Bold); BorderStyle="None"
            }

            $bEd = New-Object System.Windows.Forms.Button -Property @{
                Text=$editIcon; Location="536,$($y+1)"; Size="32,24"; Font=New-Object System.Drawing.Font("Segoe UI Symbol",9.5); FlatStyle="Flat"
                BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary; Tag=$rule
            }
            $bEd.FlatAppearance.BorderSize = 0
            $toolTip.SetToolTip($bEd, (Get-LocText "TipEditRule"))
            $bEd.Add_Click({
                $tr = $this.Tag; $out = Show-RuleDialog $form $tr
                if ($null -ne $out) {
                    if ($out.Mode -eq "ReplaceAll") { $script:Rules.Clear(); foreach ($nr in $out.Rules) { [void]$script:Rules.Add($nr) } }
                    else { $ed=$out.Rule; $tr.Name=$ed.Name; $tr.Op1=$ed.Op1; $tr.Val1=$ed.Val1; $tr.Expr1=$ed.Expr1; $tr.Op2=$ed.Op2; $tr.Val2=$ed.Val2; $tr.Expr2=$ed.Expr2; $tr.Active=$ed.Active; $tr.TargetFolder=$ed.TargetFolder }
                    Rebuild-RulesPanel; Request-DelayedSaveConfig
                }
            })

            $bDl = New-Object System.Windows.Forms.Button -Property @{
                Text="X"; Location="573,$($y+1)"; Size="26,24"; ForeColor=[System.Drawing.Color]::FromArgb(239, 68, 68); FlatStyle="Flat"
                BackColor=$script:Theme.ButtonBg; Enabled=($script:Rules.Count -gt 1); Tag=$rule
            }
            $bDl.FlatAppearance.BorderSize = 0
            $toolTip.SetToolTip($bDl, (Get-LocText "TipDeleteRule"))
            $bDl.Add_Click({
                if ($script:Rules.Count -le 1) { return }
                $tr = $this.Tag; $res = Show-DeleteRuleDialog $form $tr
                if ($res.Action -eq "Cancel") { return }
                if ($res.Action -eq "ExtendLeft" -and $null -ne $res.LeftOrig) { $res.LeftOrig.Op2=$res.LeftNew.Op2; $res.LeftOrig.Val2=$res.LeftNew.Val2; $res.LeftOrig.Expr2=$res.LeftNew.Expr2 }
                elseif ($res.Action -eq "ExtendRight" -and $null -ne $res.RightOrig) { $res.RightOrig.Op1=$res.RightNew.Op1; $res.RightOrig.Val1=$res.RightNew.Val1; $res.RightOrig.Expr1=$res.RightNew.Expr1 }
                [void]$script:Rules.Remove($tr); Rebuild-RulesPanel; Request-DelayedSaveConfig
            })

            $pnlRules.Controls.AddRange(@($chk,$lbl,$cmb,$ind,$bEd,$bDl))
            $script:RuleRows += [PSCustomObject]@{ Rule=$rule; ChkActive=$chk; CmbFolder=$cmb; LblIndicator=$ind }
        }
    } finally { $pnlRules.ResumeLayout() }
    Refresh-FolderUI
}

function Set-RunningUI([bool]$Running) {
    $script:IsRunning = $Running
    Save-AppState $Running
    $pnlCard1.Enabled = (-not $Running)
    $pnlCard2.Enabled = (-not $Running -and (-not $rdoRenameOnly.Checked))
    $btnReset.Enabled    = (-not $Running)
    $btnSettings.Enabled = (-not $Running)
    $btnContext.Enabled  = (-not $Running)
    $btnHelp.Enabled     = (-not $Running)

    if ($Running) {
        $btnUndo.Enabled = $false
        $btnAction.Text = (Get-LocText "BtnStop")
        $btnAction.BackColor = $script:Theme.DangerBg
        $btnAction.ForeColor = $script:Theme.DangerText
    } else {
        $btnAction.BackColor = $script:Theme.Accent
        $btnAction.ForeColor = $script:Theme.AccentText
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
    $cfg = [ordered]@{
        ConfigVersion=2; Language=$script:LanguageSetting; SourceFolder=(Get-CurrentSourcePath); TargetMode=$tMode; TargetFolder=$savedTarget
        NoSubfolders=$chkNoSubfolders.Checked; IncludeSubfolders=$chkSubfolders.Checked; OperationMode=$opMode
        PrefixRatioInName=[bool]$script:UserPrefixRatioChecked; PrefixDecimalComma=[bool]$script:PrefixDecimalComma; MaxCheckedRatio=$script:MaxCheckedRatio; RatioTolerance=$script:RatioTolerance
        UncheckedExtensions=@($script:UncheckedExtensions); FolderPool=@($script:FolderPool); Rules=$rulesData
    }
    try { Write-TextFileAtomic $ConfigPath ($cfg | ConvertTo-Json -Depth 5) }
    catch { Write-ErrorLog "Failed to save config.json: $($_.Exception.Message)" }
}

function Load-Config {
    if (Test-Path -LiteralPath $ConfigPath) {
        try {
            $cfg = (Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8) | ConvertFrom-Json
            if ($null -ne $cfg.SourceFolder) { Set-PathBoxDisplay ([string]$cfg.SourceFolder) $true }
            if ($null -ne $cfg.TargetMode) {
                if ($cfg.TargetMode -eq "EachSub") { $rdoDestEachSub.Checked = $true }
                elseif ($cfg.TargetMode -eq "Custom") { $rdoDestCustom.Checked = $true }
                else { $rdoDestWork.Checked = $true }
            } elseif ($null -ne $cfg.UseSourceAsTarget) {
                if ($cfg.UseSourceAsTarget) { $rdoDestWork.Checked = $true } else { $rdoDestCustom.Checked = $true }
            }
            if ($null -ne $cfg.TargetFolder) { Set-PathBoxDisplay ([string]$cfg.TargetFolder) $false }
            if ($null -ne $cfg.NoSubfolders) { $chkNoSubfolders.Checked = [bool]$cfg.NoSubfolders }
            if ($null -ne $cfg.IncludeSubfolders) { $chkSubfolders.Checked = [bool]$cfg.IncludeSubfolders }
            if ($null -ne $cfg.MaxCheckedRatio -and ([double]$cfg.MaxCheckedRatio -gt 1.0 -and [double]$cfg.MaxCheckedRatio -le 999.0)) { $script:MaxCheckedRatio = [double]$cfg.MaxCheckedRatio }
            if ($null -ne $cfg.RatioTolerance -and ([double]$cfg.RatioTolerance -ge 0.0 -and [double]$cfg.RatioTolerance -le 0.1)) { $script:RatioTolerance = [double]$cfg.RatioTolerance }
            if ($null -ne $cfg.UncheckedExtensions) {
                $script:UncheckedExtensions.Clear()
                foreach ($ue in $cfg.UncheckedExtensions) { if (-not [string]::IsNullOrWhiteSpace([string]$ue)) { [void]$script:UncheckedExtensions.Add(([string]$ue).ToLowerInvariant()) } }
            }
            if ($null -ne $cfg.PrefixDecimalComma) { $script:PrefixDecimalComma = [bool]$cfg.PrefixDecimalComma }
            if ($null -ne $cfg.PrefixRatioInName) {
                $script:UserPrefixRatioChecked = [bool]$cfg.PrefixRatioInName
                $chkPrefixRatio.Checked = $script:UserPrefixRatioChecked
            }
            if ($cfg.OperationMode -eq "Rename") { $rdoRenameOnly.Checked = $true }
            elseif ($cfg.OperationMode -eq "Move") { $rdoMove.Checked = $true }
            else { $rdoCopy.Checked = $true }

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
    Repair-ContextMenu; Update-PrefixTooltip
    Update-TargetPathUI; Rebuild-RulesPanel; Update-ContextMenuButton; Update-UndoButton
    $script:ConfigLoaded = $true
}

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
            if ($ans -eq [System.Windows.Forms.DialogResult]::Yes) {
                Set-PathBoxDisplay $reqFolder $true
                Update-TargetPathUI; Invoke-ScanFolderTypes; Refresh-FolderUI; Request-DelayedSaveConfig
            }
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
    if ($fbd.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK) {
        Set-PathBoxDisplay $fbd.SelectedPath $true
        Update-TargetPathUI; Invoke-ScanFolderTypes; Refresh-FolderUI; Request-DelayedSaveConfig
    }
    $fbd.Dispose()
})
$btnScanContent.Add_Click({ Invoke-ScanFolderTypes })
$chkSubfolders.Add_CheckedChanged({ if (-not $script:IsUpdatingUI) { Invoke-ScanFolderTypes; Request-DelayedSaveConfig } })

$txtSource.Add_Enter({
    $script:IsFormattingPath = $true
    $txtSource.Text = $script:SourcePathFull
    $script:IsFormattingPath = $false
})
$txtSource.Add_Leave({
    $script:SourcePathFull = $txtSource.Text.Trim()
    Set-PathBoxDisplay $script:SourcePathFull $true
    Update-TargetPathUI; Refresh-FolderUI
    $isRenOnly = $rdoRenameOnly.Checked
    $eachSub = ($rdoDestEachSub.Checked -and (-not $isRenOnly))
    $incSub = ($chkSubfolders.Checked -or $eachSub)
    $k = "$($script:SourcePathFull)|$incSub|$eachSub|$isRenOnly"
    if ($k -ne $script:LastScannedKey) { Invoke-ScanFolderTypes }
})
$txtSource.Add_TextChanged({
    if ($script:IsFormattingPath) { return }
    $script:SourcePathFull = $txtSource.Text.Trim()
    if ($rdoDestWork.Checked -and (-not $rdoRenameOnly.Checked)) { Set-PathBoxDisplay $script:SourcePathFull $false }
    Request-DelayedSaveConfig
})

$btnBrowseTarget.Add_Click({
    $fbd = New-Object System.Windows.Forms.FolderBrowserDialog -Property @{ Description=(Get-LocText "BrowseTargetDesc") }
    $curTgt = Get-CurrentTargetPath
    if (-not [string]::IsNullOrWhiteSpace($curTgt) -and (Test-Path -LiteralPath $curTgt)) { $fbd.SelectedPath = $curTgt }
    if ($fbd.ShowDialog($form) -eq [System.Windows.Forms.DialogResult]::OK) {
        Set-PathBoxDisplay $fbd.SelectedPath $false
        Refresh-FolderUI; Request-DelayedSaveConfig
    }
    $fbd.Dispose()
})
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

$chkNoSubfolders.Add_CheckedChanged({ Refresh-FolderUI; Request-DelayedSaveConfig })
$rdoCopy.Add_CheckedChanged({
    if ($rdoCopy.Checked) { Update-TargetPathUI; Refresh-FolderUI; if ($script:ConfigLoaded) { Invoke-ScanFolderTypes }; Request-DelayedSaveConfig }
})
$rdoMove.Add_CheckedChanged({
    if ($rdoMove.Checked) { Update-TargetPathUI; Refresh-FolderUI; if ($script:ConfigLoaded) { Invoke-ScanFolderTypes }; Request-DelayedSaveConfig }
})
$rdoRenameOnly.Add_CheckedChanged({
    if ($rdoRenameOnly.Checked) { Update-TargetPathUI; Refresh-FolderUI; if ($script:ConfigLoaded) { Invoke-ScanFolderTypes }; Request-DelayedSaveConfig }
})
$chkPrefixRatio.Add_CheckedChanged({
    if (-not $script:IsUpdatingUI -and $chkPrefixRatio.Enabled) {
        $script:UserPrefixRatioChecked = $chkPrefixRatio.Checked
        Request-DelayedSaveConfig
    }
})
$lstFolders.Add_SelectedIndexChanged({ Update-RenameButtonState })

$btnAddRule.Add_Click({
    $out = Show-RuleDialog $form
    if ($null -ne $out) {
        if ($out.Mode -eq "ReplaceAll") { $script:Rules.Clear(); foreach ($nr in $out.Rules) { [void]$script:Rules.Add($nr) } }
        else { [void]$script:Rules.Add($out.Rule) }
        Rebuild-RulesPanel; Request-DelayedSaveConfig
    }
})

$btnAddFolder.Add_Click({
    $nn = $txtNewFolder.Text.Trim()
    if (-not (Test-ValidFolderName $nn)) { [void](Show-AppMessage (Get-LocText "InvalidFolderMsg") (Get-LocText "InvalidFolderTitle") "OK" "Warning"); return }
    if ($script:FolderPool | Where-Object { $_.Equals($nn,[System.StringComparison]::OrdinalIgnoreCase) }) { [void](Show-AppMessage (Get-LocText "FolderAlreadyExists" $nn) (Get-LocText "InfoTitle") "OK" "Information"); return }
    $script:FolderPool.Insert(0,$nn); $txtNewFolder.Clear(); Refresh-FolderUI; $lstFolders.SelectedIndex=0; Request-DelayedSaveConfig
})
$txtNewFolder.Add_KeyDown({ param($s,$e); if ($e.KeyCode -eq "Enter") { $e.SuppressKeyPress=$true; $btnAddFolder.PerformClick() } })

$btnRenameFolder.Add_Click({
    if ($rdoRenameOnly.Checked -or ($rdoDestCustom.Checked -and $chkNoSubfolders.Checked) -or $rdoDestEachSub.Checked) { return }
    if ($null -eq $lstFolders.SelectedItem) { [void](Show-AppMessage (Get-LocText "SelectFolderInList") (Get-LocText "InfoTitle") "OK" "Information"); return }
    $old = $lstFolders.SelectedItem.Name
    $tRoot = Get-CurrentTargetPath
    if (-not [string]::IsNullOrWhiteSpace($tRoot) -and [System.IO.Directory]::Exists((Join-Path $tRoot $old))) {
        [void](Show-AppMessage (Get-LocText "CannotRenameExistingFolder" $old) (Get-LocText "ForbiddenTitle") "OK" "Warning"); return
    }
    $new = Show-RenameDialog $form $old
    if ($null -eq $new -or $new -eq $old) { return }
    if (-not (Test-ValidFolderName $new)) { [void](Show-AppMessage (Get-LocText "InvalidFolderMsg") (Get-LocText "ErrorTitle") "OK" "Error"); return }
    $poolIdx = $script:FolderPool.IndexOf($old)
    for ($i=0;$i -lt $script:FolderPool.Count;$i++) { if ($i -ne $poolIdx -and $script:FolderPool[$i].Equals($new,[System.StringComparison]::OrdinalIgnoreCase)) { [void](Show-AppMessage (Get-LocText "FolderAlreadyExists" $new) (Get-LocText "WarningTitle") "OK" "Warning"); return } }
    if ($poolIdx -ge 0) { $script:FolderPool[$poolIdx] = $new }
    foreach ($r in $script:Rules) { if ($r.TargetFolder -eq $old) { $r.TargetFolder=$new } }
    Refresh-FolderUI
    for ($v=0;$v -lt $lstFolders.Items.Count;$v++) { if ($lstFolders.Items[$v].Name -eq $new) { $lstFolders.SelectedIndex=$v; break } }
    Request-DelayedSaveConfig
})

$btnDeleteFolder.Add_Click({
    if ($null -eq $lstFolders.SelectedItem) { [void](Show-AppMessage (Get-LocText "SelectFolderInList") (Get-LocText "InfoTitle") "OK" "Information"); return }
    if ($script:FolderPool.Count -le 1) { return }
    $sel = $lstFolders.SelectedItem.Name
    if (@($script:Rules | Where-Object { $_.Active -and $_.TargetFolder -eq $sel }).Count -gt 0) { return }
    [void]$script:FolderPool.Remove($sel); Refresh-FolderUI; Request-DelayedSaveConfig
})

$btnSettings.Add_Click({ Show-SettingsDialog $form })
$btnHelp.Add_Click({ Show-HelpDialog $form })

$btnContext.Add_Click({
    try {
        if (Test-ContextMenuInstalled) {
            Remove-Item -Path $RegDirKey -Recurse -Force -ErrorAction SilentlyContinue; Remove-Item -Path $RegBgKey -Recurse -Force -ErrorAction SilentlyContinue
            Update-ContextMenuButton; [void](Show-AppMessage (Get-LocText "ContextRemovedMsg") (Get-LocText "DoneTitle") "OK" "Information")
        } else {
            Install-ContextMenu
            Update-ContextMenuButton; [void](Show-AppMessage (Get-LocText "ContextAddedMsg") (Get-LocText "DoneTitle") "OK" "Information")
        }
    } catch { [void](Show-AppMessage (Get-LocText "ContextErrorMsg" $_.Exception.Message) (Get-LocText "ErrorTitle") "OK" "Error") }
})

$btnReset.Add_Click({
    if ((Show-AppMessage (Get-LocText "ResetConfirmMsg") (Get-LocText "ResetConfirmTitle") "YesNo" "Question") -eq [System.Windows.Forms.DialogResult]::Yes) {
        $script:Rules.Clear(); $script:FolderPool.Clear(); $script:UncheckedExtensions.Clear()
        foreach ($dr in (Get-DefaultRules)) { [void]$script:Rules.Add($dr); [void]$script:FolderPool.Add($dr.TargetFolder) }
        $script:MaxCheckedRatio = 3.0; $script:RatioTolerance = 0.005; $script:UserPrefixRatioChecked = $true; $script:PrefixDecimalComma = $true; $chkPrefixRatio.Checked = $true
        $rdoCopy.Checked=$true; $rdoDestWork.Checked=$true; $chkNoSubfolders.Checked=$false; $chkSubfolders.Checked=$false
        Update-TargetPathUI; Rebuild-RulesPanel; Invoke-ScanFolderTypes; Request-DelayedSaveConfig
    }
})
