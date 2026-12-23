# Builds the release files in dist\ from the launcher, the app, LICENSE and README:
#   SortMyShots-<version>-setup.exe  - installer (needs Inno Setup 6, https://jrsoftware.org/isinfo.php)
#   SortMyShots-<version>.zip        - portable version
# Older files in dist\ are deleted (history is in git and in GitHub Releases).
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-release.ps1
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

$verLine = Select-String -LiteralPath (Join-Path $root "SortMyShots.ps1") -Pattern '^\$AppVersion = "([0-9.]+)"' | Select-Object -First 1
if (-not $verLine) { throw "Version not found in SortMyShots.ps1" }
$version = $verLine.Matches[0].Groups[1].Value

& (Join-Path $PSScriptRoot "build-launcher.ps1")
if ($LASTEXITCODE -ne 0 -and $null -ne $LASTEXITCODE) { throw "Launcher build failed" }

$dist  = Join-Path $root "dist"
$stage = Join-Path $dist "SortMyShots"
if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
New-Item -ItemType Directory -Path "$stage\app\lib", "$stage\app\lang", "$stage\app\fonts" -Force | Out-Null

Copy-Item -LiteralPath (Join-Path $root "SortMyShots.exe"), (Join-Path $root "SortMyShots.ps1"), (Join-Path $root "LICENSE"), (Join-Path $root "README.md"), (Join-Path $root "CHANGELOG.md") -Destination $stage
Copy-Item -Path (Join-Path $root "app\lib\*.ps1") -Destination "$stage\app\lib"
Copy-Item -LiteralPath (Join-Path $root "app\lib\ui.cs") -Destination "$stage\app\lib"
Copy-Item -Path (Join-Path $root "app\fonts\*") -Include *.ttf, *.txt -Destination "$stage\app\fonts"
Copy-Item -Path (Join-Path $root "app\lang\*.json") -Destination "$stage\app\lang"
Copy-Item -LiteralPath (Join-Path $root "app\SortMyShots.ico"), (Join-Path $root "app\SortMyShots debug.bat") -Destination "$stage\app"

Get-ChildItem -LiteralPath $dist -File | Where-Object { $_.Name -match '^(SortMyShots|PhotoRatioSorter)-[0-9.]+(-setup\.exe|\.zip)$' } | Remove-Item -Force
$zip = Join-Path $dist "SortMyShots-$version.zip"
# ZIP built with .NET and "/" in entry names (Compress-Archive of PowerShell 5.1 writes "\", which some unzip tools mishandle)
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$archive = [System.IO.Compression.ZipFile]::Open($zip, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($file in Get-ChildItem -LiteralPath $stage -Recurse -File) {
        $entryName = "SortMyShots/" + $file.FullName.Substring($stage.Length + 1).Replace('\', '/')
        [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $file.FullName, $entryName, [System.IO.Compression.CompressionLevel]::Optimal)
    }
} finally { $archive.Dispose() }

# Installer from the same files
$iscc = @("$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:ProgramFiles\Inno Setup 6\ISCC.exe") |
    Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if ($iscc) {
    & $iscc /Q "/DAppVersion=$version" "/DStageDir=$stage" "/DOutDir=$dist" (Join-Path $PSScriptRoot "installer\SortMyShots.iss")
    if ($LASTEXITCODE -ne 0) { throw "Installer build failed" }
    $setup = Join-Path $dist "SortMyShots-$version-setup.exe"
    Write-Host "Installer: $setup ($([Math]::Round((Get-Item -LiteralPath $setup).Length / 1KB)) KB)"
} else {
    Write-Warning "Inno Setup 6 not found - only the ZIP was built, the installer is missing."
}
Remove-Item -LiteralPath $stage -Recurse -Force
Write-Host "Release ZIP: $zip ($([Math]::Round((Get-Item -LiteralPath $zip).Length / 1KB)) KB)"
