# Builds SortMyShots.exe (the launcher) next to SortMyShots.ps1.
# Uses csc.exe of .NET Framework 4, which is part of Windows 10/11 - nothing to install.
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-launcher.ps1
$root = Split-Path -Parent $PSScriptRoot
$csc  = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path -LiteralPath $csc)) { $csc = Join-Path $env:WINDIR "Microsoft.NET\Framework\v4.0.30319\csc.exe" }
if (-not (Test-Path -LiteralPath $csc)) { Write-Error "C# compiler (csc.exe) of .NET Framework 4 not found."; exit 1 }

$src = Join-Path $PSScriptRoot "launcher\Launcher.cs"
$ico = Join-Path $root "app\SortMyShots.ico"
$out = Join-Path $root "SortMyShots.exe"

& $csc /nologo /target:winexe /platform:anycpu /optimize+ "/win32icon:$ico" "/out:$out" /reference:System.Windows.Forms.dll $src
if ($LASTEXITCODE -ne 0) { Write-Error "Build failed."; exit 1 }
Write-Host "Launcher built: $out ($((Get-Item -LiteralPath $out).Length) bytes)"
