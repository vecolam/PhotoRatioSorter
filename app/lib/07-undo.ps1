# Sort My Shots - Undo button
# Loaded by SortMyShots.ps1 (dot-sourced, shares its variables). Do not run on its own.

# ==============================================================================
# UNDO Button (Safe Undo with file size & timestamp verification)
# ==============================================================================
$btnUndo.Add_Click({
    if ([string]::IsNullOrWhiteSpace($script:UndoPath)) { $script:UndoPath = $UndoPath }
    if (-not (Test-Path -LiteralPath $script:UndoPath)) { Update-UndoButton; return }
    try {
        $undo = (Get-Content -LiteralPath $script:UndoPath -Raw -Encoding UTF8) | ConvertFrom-Json
    } catch {
        Write-ErrorLog "Failed to load Undo history ('$($script:UndoPath)'): $($_.Exception.Message)"
        [void](Show-AppMessage (Get-LocText "UndoCorruptMsg") (Get-LocText "ErrorTitle") "OK" "Error"); return
    }

    $ops = @($undo.Operations)
    $dirs = @($undo.CreatedFolders)
    $isUndoRename = ($undo.Mode -eq "Rename")
    $isUndoMove = ($undo.Mode -eq "Move" -or $isUndoRename)
    # Overwritten files with a backup (this version) can be restored; without one (older versions) they are skipped
    $noBackup = { param($o) ($o.Overwritten -and [string]::IsNullOrWhiteSpace([string]$o.BackupPath)) }
    $overwrittenCnt = @($ops | Where-Object { & $noBackup $_ }).Count

    $modeTitle = if ($isUndoRename) { Get-LocText "ModeRenameLabel" } elseif ($isUndoMove) { Get-LocText "ModeMoveLabel" } else { Get-LocText "ModeCopyLabel" }
    $sbUndo = New-Object System.Text.StringBuilder
    [void]$sbUndo.AppendLine((Get-LocText "UndoConfirmHdr"))
    [void]$sbUndo.AppendLine((Get-LocText "UndoTimestamp" $undo.Timestamp))
    [void]$sbUndo.AppendLine((Get-LocText "UndoOrigMode" $modeTitle))
    [void]$sbUndo.AppendLine((Get-LocText "UndoSourceDir" (Format-ShortPath ([string]$undo.SourceDir) 72)))
    if (-not $isUndoRename) {
        [void]$sbUndo.AppendLine((Get-LocText "UndoTargetRoot" (Format-ShortPath ([string]$undo.TargetRoot) 72)))
    }
    [void]$sbUndo.AppendLine("")

    $actCount = $ops.Count - $overwrittenCnt
    if ($isUndoRename) {
        [void]$sbUndo.AppendLine((Get-LocText "UndoActRename" $actCount))
    } elseif ($isUndoMove) {
        [void]$sbUndo.AppendLine((Get-LocText "UndoActMove" $actCount))
    } else {
        [void]$sbUndo.AppendLine((Get-LocText "UndoActCopy" $actCount))
    }
    foreach ($op in $ops) {
        if (& $noBackup $op) {
            [void]$sbUndo.AppendLine((Get-LocText "UndoSkippedOverwritten" (Format-ShortPath ([string]$op.Destination) 65)))
        } elseif ($isUndoMove) {
            [void]$sbUndo.AppendLine("  • $(Format-ShortPath ([string]$op.Destination) 40)  --->  $(Format-ShortPath ([string]$op.Source) 40)")
        } else {
            [void]$sbUndo.AppendLine((Get-LocText "UndoDeleteCopyLine" (Format-ShortPath ([string]$op.Destination) 70)))
        }
        if ($op.Overwritten -and -not (& $noBackup $op)) {
            [void]$sbUndo.AppendLine((Get-LocText "UndoRestoreBackupLine" (Format-ShortPath ([string]$op.Destination) 60)))
        }
    }

    if ($dirs.Count -gt 0) {
        [void]$sbUndo.AppendLine((Get-LocText "UndoDirsHeader"))
        foreach ($d in $dirs) { [void]$sbUndo.AppendLine("  • $(Format-ShortPath ([string]$d) 72)") }
    }
    if ($overwrittenCnt -gt 0) {
        [void]$sbUndo.AppendLine((Get-LocText "UndoOverwrittenWarn" $overwrittenCnt))
    }
    [void]$sbUndo.AppendLine((Get-LocText "UndoFinalQuestion"))

    $dlgUndo = New-Object System.Windows.Forms.Form -Property @{
        Text=(Get-LocText "UndoDlgTitle"); Size="700,480"; StartPosition="CenterParent"; FormBorderStyle="FixedDialog"; MaximizeBox=$false; MinimizeBox=$false; Font=(New-AppFont 9.75)
        BackColor=$script:Theme.WindowBg; ForeColor=$script:Theme.TextPrimary
    }
    Set-DialogStyle $dlgUndo

    $txtU = New-Object System.Windows.Forms.TextBox -Property @{
        Location="15,15"; Size="655,365"; Multiline=$true; ReadOnly=$true; ScrollBars="Both"; WordWrap=$false; TabStop=$false
        BackColor=$script:Theme.InnerBg; ForeColor=$script:Theme.TextPrimary; Text=$sbUndo.ToString()
    }
    $bUndoGo = New-Object UiButton -Property @{ Text=(Get-LocText "BtnUndoExecute"); Location="400,394"; Size="140,34"; FlatStyle="Flat"; DialogResult="OK"; BackColor=$script:Theme.DangerBg; ForeColor=$script:Theme.DangerText }
    $bUndoGo.FlatAppearance.BorderSize = 0
    $bUndoCan = New-Object UiButton -Property @{ Text=(Get-LocText "BtnCancel"); Location="550,394"; Size="120,34"; FlatStyle="Flat"; DialogResult="Cancel"; BackColor=$script:Theme.ButtonBg; ForeColor=$script:Theme.TextPrimary }
    $bUndoCan.FlatAppearance.BorderColor = $script:Theme.ButtonBorder
    $dlgUndo.Controls.AddRange(@($txtU,$bUndoGo,$bUndoCan)); $dlgUndo.AcceptButton=$bUndoGo; $dlgUndo.CancelButton=$bUndoCan
    $dlgUndo.Add_Shown({ Clear-DialogTextSelection $dlgUndo $bUndoGo })
    $uRes = $dlgUndo.ShowDialog($form); $dlgUndo.Dispose()
    if ($uRes -ne [System.Windows.Forms.DialogResult]::OK) { return }

    Start-ErrorLogSection "Undo"
    $restored = 0; $removedDirs = 0; $undoErrs = 0; $skippedModified = 0; $restoredBackups = 0

    # A big video is moved back in the background: the window must not start or close anything meanwhile
    $script:IsRunning = $true; $form.Enabled = $false; $form.UseWaitCursor = $true
    for ($i = $ops.Count - 1; $i -ge 0; $i--) {
        $op = $ops[$i]
        if (& $noBackup $op) { continue }
        try {
            if (Test-Path -LiteralPath $op.Destination) {
                if ($null -ne $op.DestSize -and $null -ne $op.DestTicks) {
                    $curInfo = [System.IO.FileInfo]::new($op.Destination)
                    if ($curInfo.Length -ne [long]$op.DestSize -or $curInfo.LastWriteTimeUtc.Ticks -ne [long]$op.DestTicks) {
                        $skippedModified++; $undoErrs++
                        Write-ErrorLog "Undo skipped (file modified externally): '$($op.Destination)' was edited or replaced after sorting."
                        continue
                    }
                }
                if ($isUndoMove) {
                    $srcParent = [System.IO.Path]::GetDirectoryName($op.Source)
                    if (-not [System.IO.Directory]::Exists($srcParent)) { [void][System.IO.Directory]::CreateDirectory($srcParent) }
                    if (-not (Test-Path -LiteralPath $op.Source)) {
                        Invoke-FileTransfer ([string]$op.Destination) ([string]$op.Source) $true
                        $restored++
                    } else {
                        $undoErrs++; Write-ErrorLog "Undo (Move/Rename): Another file already exists at original path '$($op.Source)'."
                    }
                } else {
                    Remove-Item -LiteralPath $op.Destination -Force
                    $restored++
                }
            }
            # Put back the file that this action had overwritten
            $bp = [string]$op.BackupPath
            if ($op.Overwritten -and $bp -and (Test-Path -LiteralPath $bp) -and -not (Test-Path -LiteralPath $op.Destination)) {
                [System.IO.File]::Move($bp, [string]$op.Destination)
                Remove-EmptyBackupDirs $bp
                $restoredBackups++
            }
        } catch {
            $undoErrs++; Write-ErrorLog "Undo error for '$($op.Destination)': $($_.Exception.Message)"
        }
    }
    $script:IsRunning = $false; $form.Enabled = $true; $form.UseWaitCursor = $false

    # Backups that could not be put back (e.g. the file was edited meanwhile) go to the Recycle Bin instead of lingering hidden
    foreach ($op in $ops) {
        $bp = [string]$op.BackupPath
        if ($bp -and (Test-Path -LiteralPath $bp)) {
            Write-ErrorLog "Undo: backup of overwritten file could not be restored to '$($op.Destination)', moved to Recycle Bin: '$bp'"
            if (Send-ToRecycleBin $bp) { Remove-EmptyBackupDirs $bp }
        }
    }

    for ($i = $dirs.Count - 1; $i -ge 0; $i--) {
        $d = [string]$dirs[$i]
        try {
            if ([System.IO.Directory]::Exists($d)) {
                $entries = [System.IO.Directory]::GetFileSystemEntries($d)
                if ($entries.Count -eq 0) {
                    [System.IO.Directory]::Delete($d)
                    $removedDirs++
                }
            }
        } catch {
            $undoErrs++; Write-ErrorLog "Failed to remove empty folder '$d': $($_.Exception.Message)"
        }
    }

    try { Remove-Item -LiteralPath $script:UndoPath -Force }
    catch { $undoErrs++; Write-ErrorLog "Failed to remove '$($script:UndoPath)': $($_.Exception.Message)" }

    Update-UndoButton; Refresh-FolderUI; Invoke-ScanFolderTypes -Quiet

    $uMsg = (Get-LocText "UndoDoneHeader")
    $uMsg += if ($isUndoRename) { Get-LocText "UndoDoneRenamed" $restored }
             elseif ($isUndoMove) { Get-LocText "UndoDoneMoved" $restored }
             else { Get-LocText "UndoDoneCopied" $restored }
    $uMsg += (Get-LocText "UndoDoneDirs" $removedDirs)
    if ($restoredBackups -gt 0) { $uMsg += (Get-LocText "UndoDoneBackups" $restoredBackups) }
    if ($skippedModified -gt 0) { $uMsg += (Get-LocText "UndoDoneSkippedMod" $skippedModified) }
    if ($undoErrs -gt 0) { $uMsg += (Get-LocText "UndoDoneErrs" $undoErrs) }
    $lblStatus.Text = (Get-LocText "UndoDoneStatus" $restored $removedDirs $undoErrs)
    Show-SummaryDialog $form $uMsg $undoErrs $false (Get-LocText "SumTitleUndo")
})

$form.Add_FormClosing({
    param($s,$e)
    if ($script:IsRunning) {
        $ans = (Show-AppMessage (Get-LocText "ClosingRunningMsg") (Get-LocText "ClosingRunningTitle") "YesNo" "Warning")
        if ($ans -eq [System.Windows.Forms.DialogResult]::Yes) { $script:CancelRequested = $true; $lblStatus.Text = (Get-LocText "StatusStopping") }
        $e.Cancel = $true; return
    }
    $script:SaveDelayTimer.Stop(); $script:SavePending = $false
    Save-Config
})

$form.Add_Shown({
    Disable-Mnemonics $form
    Invoke-ScanFolderTypes
    # No control starts focused (the folder box would show its full path with the text selected)
    $form.ActiveControl = $null
})
