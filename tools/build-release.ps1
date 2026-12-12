# Builds the release ZIP: dist\PhotoRatioSorter-<version>.zip with the launcher, the app, LICENSE and README.
# Older ZIPs in dist\ are deleted (history is in git and in GitHub Releases).
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-release.ps1
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

$verLine = Select-String -LiteralPath (Join-Path $root "PhotoRatioSorter.ps1") -Pattern '^\$AppVersion = "([0-9.]+)"' | Select-Object -First 1
if (-not $verLine) { throw "Version not found in PhotoRatioSorter.ps1" }
$version = $verLine.Matches[0].Groups[1].Value

& (Join-Path $PSScriptRoot "build-launcher.ps1")
if ($LASTEXITCODE -ne 0 -and $null -ne $LASTEXITCODE) { throw "Launcher build failed" }

$dist  = Join-Path $root "dist"
$stage = Join-Path $dist "PhotoRatioSorter"
if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
New-Item -ItemType Directory -Path "$stage\app\lib", "$stage\app\lang" -Force | Out-Null

Copy-Item -LiteralPath (Join-Path $root "PhotoRatioSorter.exe"), (Join-Path $root "PhotoRatioSorter.ps1"), (Join-Path $root "LICENSE"), (Join-Path $root "README.md"), (Join-Path $root "CHANGELOG.md") -Destination $stage
Copy-Item -Path (Join-Path $root "app\lib\*.ps1") -Destination "$stage\app\lib"
Copy-Item -Path (Join-Path $root "app\lang\*.json") -Destination "$stage\app\lang"
Copy-Item -LiteralPath (Join-Path $root "app\PhotoRatioSorter.ico"), (Join-Path $root "app\PhotoRatioSorter debug.bat") -Destination "$stage\app"

Get-ChildItem -LiteralPath $dist -Filter "PhotoRatioSorter-*.zip" | Remove-Item -Force
$zip = Join-Path $dist "PhotoRatioSorter-$version.zip"
# ZIP built with .NET and "/" in entry names (Compress-Archive of PowerShell 5.1 writes "\", which some unzip tools mishandle)
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$archive = [System.IO.Compression.ZipFile]::Open($zip, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($file in Get-ChildItem -LiteralPath $stage -Recurse -File) {
        $entryName = "PhotoRatioSorter/" + $file.FullName.Substring($stage.Length + 1).Replace('\', '/')
        [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $file.FullName, $entryName, [System.IO.Compression.CompressionLevel]::Optimal)
    }
} finally { $archive.Dispose() }
Remove-Item -LiteralPath $stage -Recurse -Force
Write-Host "Release ZIP: $zip ($([Math]::Round((Get-Item -LiteralPath $zip).Length / 1KB)) KB)"
