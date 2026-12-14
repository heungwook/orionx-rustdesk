# Brands the RustDesk source tree with the www.ntsolutions.kr icon (build\branding, copied from
# CompanyWeb NTSolutions.kr/site/public). Text branding (version info, publisher) is in
# orionx-1.5.3.patch. Run after the patch, before build.ps1.
#  - apple-touch-icon.png (180 px, white background) is un-blended from white into alpha, cropped to
#    the mark and drawn at 48..256 px; favicon-16x16.png and favicon-32x32.png are used as they are.
#  - Writes an .ico (PNG entries) to the runner icon, res\icon.ico (librustdesk.dll and the portable
#    packer) and res\tray-icon.ico, and a 256 px flutter\assets\icon.png (window icon, tray).
# PowerShell 5.1, ASCII only.
param([string]$Root = 'E:\OrionRustDesk')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$srcDir = "$Root\branding"
$src = "$Root\src\rustdesk"
$work = "$Root\out\branding"
New-Item -ItemType Directory -Force $work | Out-Null

# 1. Colour to alpha against white: c = a*C + (1-a)*255, with the smallest a that keeps C in range.
$in = New-Object System.Drawing.Bitmap "$srcDir\apple-touch-icon.png"
$w = $in.Width; $h = $in.Height
$mark = New-Object System.Drawing.Bitmap $w, $h, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$minX = $w; $minY = $h; $maxX = -1; $maxY = -1
for ($y = 0; $y -lt $h; $y++) {
  for ($x = 0; $x -lt $w; $x++) {
    $p = $in.GetPixel($x, $y)
    $a = [Math]::Max(255 - $p.R, [Math]::Max(255 - $p.G, 255 - $p.B))
    if ($a -lt 6) { $mark.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0)); continue }
    $f = 255.0 / $a
    $r = [int][Math]::Round(255 - (255 - $p.R) * $f); $g = [int][Math]::Round(255 - (255 - $p.G) * $f); $b = [int][Math]::Round(255 - (255 - $p.B) * $f)
    $mark.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($a, [Math]::Max(0, $r), [Math]::Max(0, $g), [Math]::Max(0, $b)))
    if ($a -ge 24) { if ($x -lt $minX) { $minX = $x }; if ($x -gt $maxX) { $maxX = $x }; if ($y -lt $minY) { $minY = $y }; if ($y -gt $maxY) { $maxY = $y } }
  }
}
$in.Dispose()
$side = [Math]::Max($maxX - $minX + 1, $maxY - $minY + 1)
$pad = [int][Math]::Ceiling($side * 0.04)
$cx = ($minX + $maxX + 1) / 2.0; $cy = ($minY + $maxY + 1) / 2.0
$srcRect = New-Object System.Drawing.RectangleF ([float]($cx - $side / 2.0 - $pad)), ([float]($cy - $side / 2.0 - $pad)), ([float]($side + 2 * $pad)), ([float]($side + 2 * $pad))
"mark {0}x{1} px at {2},{3}; square source {4} px" -f ($maxX - $minX + 1), ($maxY - $minY + 1), $minX, $minY, ($side + 2 * $pad)

function Render([int]$n) {
  $bmp = New-Object System.Drawing.Bitmap $n, $n, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
  $g.Clear([System.Drawing.Color]::Transparent)
  $g.DrawImage($mark, (New-Object System.Drawing.RectangleF 0, 0, $n, $n), $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose()
  $ms = New-Object System.IO.MemoryStream
  $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  , $ms.ToArray()
}

# 2. PNG per size: the site's own favicons at 16 and 32, the un-blended mark elsewhere.
$sizes = 16, 20, 24, 32, 40, 48, 64, 128, 256
$pngs = @{}
foreach ($n in $sizes) {
  if ($n -eq 16) { $pngs[$n] = [IO.File]::ReadAllBytes("$srcDir\favicon-16x16.png") }
  elseif ($n -eq 32) { $pngs[$n] = [IO.File]::ReadAllBytes("$srcDir\favicon-32x32.png") }
  else { $pngs[$n] = Render $n }
}

# 3. ICO with PNG entries (Windows Vista and later read these at every size).
$ico = New-Object System.IO.MemoryStream
$bw = New-Object System.IO.BinaryWriter $ico
$bw.Write([UInt16]0); $bw.Write([UInt16]1); $bw.Write([UInt16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
foreach ($n in $sizes) {
  $d = $pngs[$n]
  $bw.Write([byte]($n % 256)); $bw.Write([byte]($n % 256)); $bw.Write([byte]0); $bw.Write([byte]0)
  $bw.Write([UInt16]1); $bw.Write([UInt16]32); $bw.Write([UInt32]$d.Length); $bw.Write([UInt32]$offset)
  $offset += $d.Length
}
foreach ($n in $sizes) { $bw.Write($pngs[$n]) }
$bw.Flush()
[IO.File]::WriteAllBytes("$work\orionx.ico", $ico.ToArray())
[IO.File]::WriteAllBytes("$work\icon.png", $pngs[256])
$mark.Dispose()

# 4. Into the source tree.
Copy-Item "$work\orionx.ico" "$src\flutter\windows\runner\resources\app_icon.ico" -Force
Copy-Item "$work\orionx.ico" "$src\res\icon.ico" -Force
Copy-Item "$work\orionx.ico" "$src\res\tray-icon.ico" -Force
Copy-Item "$work\icon.png" "$src\flutter\assets\icon.png" -Force
"icons written: ico {0} bytes ({1} sizes), icon.png {2} bytes" -f (Get-Item "$work\orionx.ico").Length, $sizes.Count, (Get-Item "$work\icon.png").Length
