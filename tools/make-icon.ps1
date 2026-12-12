# Draws the app icon (three photo shapes: portrait, square, panorama) and saves app\PhotoRatioSorter.ico
# with sizes 16-256 px. Small sizes are stored as 32-bit bitmaps, 256 px as PNG (standard .ico layout).
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\make-icon.ps1 [-PreviewPng path.png]
param([string]$PreviewPng = "")
Add-Type -AssemblyName System.Drawing

$root   = Split-Path -Parent $PSScriptRoot
$icoOut = Join-Path $root "app\PhotoRatioSorter.ico"
$bg = [System.Drawing.ColorTranslator]::FromHtml("#2B2B2E")
$fg = [System.Drawing.ColorTranslator]::FromHtml("#D4D4D8")

function New-RoundRect([float]$X, [float]$Y, [float]$W, [float]$H, [float]$R) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = [Math]::Min($R * 2, [Math]::Min($W, $H))
    if ($d -lt 1.5) { $p.AddRectangle((New-Object System.Drawing.RectangleF($X, $Y, $W, $H))); return $p }
    $p.AddArc($X, $Y, $d, $d, 180, 90); $p.AddArc($X + $W - $d, $Y, $d, $d, 270, 90)
    $p.AddArc($X + $W - $d, $Y + $H - $d, $d, $d, 0, 90); $p.AddArc($X, $Y + $H - $d, $d, $d, 90, 90)
    $p.CloseFigure(); return $p
}

# Shapes as fractions of the icon size: x, y, width, height
$shapes = @(@(0.10, 0.14, 0.30, 0.48), @(0.46, 0.26, 0.36, 0.36), @(0.10, 0.70, 0.80, 0.18))

function New-IconBitmap([int]$Size) {
    $bmp = New-Object System.Drawing.Bitmap($Size, $Size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.Clear([System.Drawing.Color]::Transparent)
    $bgBrush = New-Object System.Drawing.SolidBrush($bg); $fgBrush = New-Object System.Drawing.SolidBrush($fg)
    $g.FillPath($bgBrush, (New-RoundRect 0 0 $Size $Size ($Size * 0.2)))
    foreach ($r in $shapes) {
        $g.FillPath($fgBrush, (New-RoundRect ($Size * $r[0]) ($Size * $r[1]) ($Size * $r[2]) ($Size * $r[3]) ($Size * 0.035)))
    }
    $g.Dispose(); $bgBrush.Dispose(); $fgBrush.Dispose()
    return $bmp
}

# 32-bit DIB entry (BITMAPINFOHEADER + bottom-up BGRA rows + empty AND mask)
function Get-DibBytes($Bmp) {
    $s = $Bmp.Width
    $ms = New-Object System.IO.MemoryStream; $bw = New-Object System.IO.BinaryWriter($ms)
    $bw.Write([uint32]40); $bw.Write([int32]$s); $bw.Write([int32]($s * 2)); $bw.Write([uint16]1); $bw.Write([uint16]32)
    $bw.Write([uint32]0); $bw.Write([uint32]0); $bw.Write([int32]0); $bw.Write([int32]0); $bw.Write([uint32]0); $bw.Write([uint32]0)
    for ($y = $s - 1; $y -ge 0; $y--) {
        for ($x = 0; $x -lt $s; $x++) { $c = $Bmp.GetPixel($x, $y); $bw.Write([byte]$c.B); $bw.Write([byte]$c.G); $bw.Write([byte]$c.R); $bw.Write([byte]$c.A) }
    }
    $maskRow = [int]([Math]::Ceiling($s / 32.0) * 4)
    $bw.Write((New-Object byte[] ($maskRow * $s)))
    $bw.Flush(); $bytes = $ms.ToArray(); $bw.Dispose(); return $bytes
}

$sizes = @(16, 20, 24, 32, 40, 48, 64, 256)
$images = @()
foreach ($sz in $sizes) {
    $bmp = New-IconBitmap $sz
    if ($sz -ge 256) {
        $ms = New-Object System.IO.MemoryStream; $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png); $data = $ms.ToArray(); $ms.Dispose()
    } else { $data = Get-DibBytes $bmp }
    if ($PreviewPng -and $sz -eq 256) { $bmp.Save($PreviewPng, [System.Drawing.Imaging.ImageFormat]::Png) }
    $bmp.Dispose()
    $images += ,@($sz, $data)
}

$fs = [System.IO.File]::Open($icoOut, [System.IO.FileMode]::Create)
$w = New-Object System.IO.BinaryWriter($fs)
$w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$images.Count)
$offset = 6 + 16 * $images.Count
foreach ($im in $images) {
    $dim = if ($im[0] -ge 256) { 0 } else { $im[0] }
    $w.Write([byte]$dim); $w.Write([byte]$dim); $w.Write([byte]0); $w.Write([byte]0)
    $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]$im[1].Length); $w.Write([uint32]$offset)
    $offset += $im[1].Length
}
foreach ($im in $images) { $w.Write([byte[]]$im[1]) }
$w.Close(); $fs.Dispose()
Write-Host "Icon saved: $icoOut"
