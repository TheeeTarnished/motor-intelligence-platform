# Generates four distinct flat-style motorcycle placeholder illustrations
# for the auth carousel. Replace the PNGs with real artwork when available;
# regenerate with:
#   powershell -NoProfile -File mobile_app\tool\generate_placeholder_motorcycles.ps1
param(
  [string]$OutputDir = (Join-Path $PSScriptRoot '..\assets\images\motorcycles')
)

Add-Type -AssemblyName System.Drawing

$Width = 1200
$Height = 900

function New-Color([int]$r, [int]$g, [int]$b) {
  return [System.Drawing.Color]::FromArgb($r, $g, $b)
}

function Draw-Shadow([System.Drawing.Graphics]$g) {
  $brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(36, 22, 32, 47))
  $g.FillEllipse($brush, 200, 745, 800, 60)
  $brush.Dispose()
}

function Draw-Wheel([System.Drawing.Graphics]$g, [float]$cx, [float]$cy, [float]$radius, [System.Drawing.Color]$accent) {
  $tire = New-Object System.Drawing.SolidBrush((New-Color 22 32 47))
  $rim = New-Object System.Drawing.SolidBrush((New-Color 240 244 250))
  $hub = New-Object System.Drawing.SolidBrush($accent)
  $ring = New-Object System.Drawing.Pen($accent, 6)

  $g.FillEllipse($tire, $cx - $radius, $cy - $radius, $radius * 2, $radius * 2)
  $g.FillEllipse($rim, $cx - $radius * 0.55, $cy - $radius * 0.55, $radius * 1.1, $radius * 1.1)
  $g.DrawEllipse($ring, $cx - $radius * 0.55, $cy - $radius * 0.55, $radius * 1.1, $radius * 1.1)
  $g.FillEllipse($hub, $cx - 13, $cy - 13, 26, 26)

  $tire.Dispose(); $rim.Dispose(); $hub.Dispose(); $ring.Dispose()
}

# $points is a flat array of x,y pairs: x1,y1,x2,y2,...
function Fill-Points([System.Drawing.Graphics]$g, [System.Drawing.Color]$color, [array]$points) {
  $count = [int]($points.Count / 2)
  $pts = New-Object 'System.Drawing.PointF[]' $count
  for ($i = 0; $i -lt $count; $i++) {
    $pts[$i] = [System.Drawing.PointF]::new([float]$points[$i * 2], [float]$points[$i * 2 + 1])
  }
  $path = New-Object System.Drawing.Drawing2D.GraphicsPath
  $path.AddLines($pts)
  $path.CloseFigure()
  $brush = New-Object System.Drawing.SolidBrush($color)
  $g.FillPath($brush, $path)
  $brush.Dispose(); $path.Dispose()
}

function Draw-Stroke([System.Drawing.Graphics]$g, [System.Drawing.Color]$color, [float]$width, [float]$x1, [float]$y1, [float]$x2, [float]$y2) {
  $pen = New-Object System.Drawing.Pen($color, $width)
  $pen.StartCap = 'Round'
  $pen.EndCap = 'Round'
  $g.DrawLine($pen, $x1, $y1, $x2, $y2)
  $pen.Dispose()
}

function Draw-Disk([System.Drawing.Graphics]$g, [System.Drawing.Color]$fill, [System.Drawing.Color]$stroke, [float]$strokeWidth, [float]$cx, [float]$cy, [float]$r) {
  $brush = New-Object System.Drawing.SolidBrush($fill)
  $pen = New-Object System.Drawing.Pen($stroke, $strokeWidth)
  $g.FillEllipse($brush, $cx - $r, $cy - $r, $r * 2, $r * 2)
  if ($strokeWidth -gt 0) { $g.DrawEllipse($pen, $cx - $r, $cy - $r, $r * 2, $r * 2) }
  $brush.Dispose(); $pen.Dispose()
}

function Draw-Bike([System.Drawing.Graphics]$g, [string]$style, [System.Drawing.Color]$body, [System.Drawing.Color]$accent) {
  $dark = New-Color 31 39 51
  $metal = New-Color 57 65 79
  $seatBlack = New-Color 22 32 47

  switch ($style) {
    'sport' {
      # exhaust first so the rear wheel overlaps its end naturally
      Draw-Stroke $g $metal 22 620 585 420 625
      Fill-Points $g $body @(
        250, 430, 340, 420, 470, 415, 580, 385, 745, 360, 890, 435,
        860, 495, 750, 520, 655, 575, 500, 585, 285, 510
      )
      Fill-Points $g (New-Color 255 255 255) @(748, 366, 830, 406, 788, 426, 730, 390)
      Draw-Stroke $g $accent 20 840 425 865 650
      Draw-Stroke $g $dark 13 760 375 835 365
      Draw-Wheel $g 375 650 118 $accent
      Draw-Wheel $g 865 650 118 $accent
    }
    'naked' {
      Draw-Stroke $g $metal 26 635 610 390 645
      Fill-Points $g $body @(
        270, 455, 355, 440, 470, 432, 585, 400, 700, 425, 728, 470,
        700, 505, 555, 512, 465, 522, 335, 532, 280, 518
      )
      Fill-Points $g $dark @(535, 518, 690, 510, 712, 600, 555, 625, 520, 575)
      Draw-Stroke $g $accent 18 845 435 865 650
      Draw-Stroke $g $dark 11 465 520 400 590
      Draw-Disk $g (New-Color 255 247 220) $body 8 842 440 40
      Draw-Stroke $g $dark 13 765 395 845 385
      Draw-Wheel $g 375 650 118 $accent
      Draw-Wheel $g 865 650 118 $accent
    }
    'scooter' {
      Draw-Stroke $g $metal 22 475 615 340 655
      Fill-Points $g $body @(
        265, 470, 475, 460, 525, 500, 535, 605, 310, 620, 265, 560
      )
      Fill-Points $g $seatBlack @(310, 433, 525, 428, 548, 470, 305, 481)
      Fill-Points $g $body @(525, 595, 755, 605, 767, 640, 535, 635)
      Fill-Points $g $body @(
        775, 623, 805, 463, 836, 397, 895, 393, 890, 467, 845, 537, 830, 627
      )
      Draw-Disk $g (New-Color 255 247 220) $body 7 882 437 28
      Draw-Stroke $g $dark 13 843 388 913 378
      Draw-Stroke $g $dark 8 876 381 896 331
      Draw-Disk $g $dark $dark 0 899 325 12
      Draw-Wheel $g 400 660 105 $accent
      Draw-Wheel $g 865 660 105 $accent
    }
    'classic' {
      Draw-Stroke $g $metal 25 655 615 370 645
      Fill-Points $g $seatBlack @(285, 455, 505, 448, 515, 492, 290, 500)
      Fill-Points $g $dark @(555, 545, 690, 535, 710, 620, 570, 632)
      Draw-Stroke $g $dark 15 430 495 645 550
      Draw-Disk $g $body $body 0 600 470 85
      Draw-Stroke $g $accent 17 848 455 865 650
      Draw-Disk $g (New-Color 255 247 220) $body 8 835 442 44
      Draw-Stroke $g $dark 13 760 405 852 395
      Draw-Stroke $g $dark 8 793 398 810 348
      Draw-Wheel $g 375 650 118 $accent
      Draw-Wheel $g 865 650 118 $accent
    }
  }
}

function New-MotorcycleImage([string]$style, [string]$fileName, [int[]]$bodyRgb, [int[]]$accentRgb) {
  $bmp = New-Object System.Drawing.Bitmap($Width, $Height)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = 'AntiAlias'
  $g.TextRenderingHint = 'AntiAliasGridFit'

  $bgTop = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    (New-Object System.Drawing.Rectangle(0, 0, $Width, $Height)),
    (New-Color 255 255 255),
    (New-Color 231 238 249),
    45
  )
  $g.FillRectangle($bgTop, 0, 0, $Width, $Height)
  $bgTop.Dispose()

  $body = New-Color $bodyRgb[0] $bodyRgb[1] $bodyRgb[2]
  $accent = New-Color $accentRgb[0] $accentRgb[1] $accentRgb[2]

  $halo = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(24, $accent.R, $accent.G, $accent.B))
  $g.FillEllipse($halo, 300, 90, 640, 640)
  $halo.Dispose()

  Draw-Shadow $g
  Draw-Bike $g $style $body $accent

  $font = New-Object System.Drawing.Font('Segoe UI', 22)
  $textBrush = New-Object System.Drawing.SolidBrush((New-Color 154 165 181))
  $sf = New-Object System.Drawing.StringFormat
  $sf.Alignment = 'Far'
  $g.DrawString('Ilustrasi placeholder - ganti dengan foto resmi', $font, $textBrush, ($Width - 30), ($Height - 50), $sf)
  $font.Dispose(); $textBrush.Dispose(); $sf.Dispose()

  $path = Join-Path $OutputDir $fileName
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  Write-Host "generated $path"
}

if (-not (Test-Path $OutputDir)) {
  New-Item -ItemType Directory -Path $OutputDir | Out-Null
}

New-MotorcycleImage 'sport'   'motorcycle_01.png' @(16, 43, 85)   @(20, 85, 192)
New-MotorcycleImage 'naked'   'motorcycle_02.png' @(20, 85, 192) @(37, 135, 91)
New-MotorcycleImage 'scooter' 'motorcycle_03.png' @(37, 135, 91) @(16, 43, 85)
New-MotorcycleImage 'classic' 'motorcycle_04.png' @(16, 43, 85) @(37, 135, 91)
