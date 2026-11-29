# Иконка «Связки»: тёмный скруглённый квадрат, провисающая верёвка и четыре бойца точками.
# Рисует средствами GDI+ и кладёт icon.png + многоразмерный icon.ico.
# Запуск: powershell -ExecutionPolicy Bypass -File tools/make_icon.ps1

Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent $PSScriptRoot
$size = 512

function New-RoundedPath([float]$x, [float]$y, [float]$w, [float]$h, [float]$r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $d = $r * 2
    $p.AddArc($x, $y, $d, $d, 180, 90)
    $p.AddArc($x + $w - $d, $y, $d, $d, 270, 90)
    $p.AddArc($x + $w - $d, $y + $h - $d, $d, $d, 0, 90)
    $p.AddArc($x, $y + $h - $d, $d, $d, 90, 90)
    $p.CloseFigure()
    return $p
}

function BezierPoint([System.Drawing.PointF]$p0, [System.Drawing.PointF]$p1,
                     [System.Drawing.PointF]$p2, [System.Drawing.PointF]$p3, [float]$t) {
    $mt = 1.0 - $t
    $a = $mt * $mt * $mt
    $b = 3.0 * $mt * $mt * $t
    $c = 3.0 * $mt * $t * $t
    $d = $t * $t * $t
    return New-Object System.Drawing.PointF(
        ($a * $p0.X + $b * $p1.X + $c * $p2.X + $d * $p3.X),
        ($a * $p0.Y + $b * $p1.Y + $c * $p2.Y + $d * $p3.Y))
}

$bmp = New-Object System.Drawing.Bitmap $size, $size, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$g.Clear([System.Drawing.Color]::Transparent)

# фон
$bgPath = New-RoundedPath 8 8 496 496 104
$bgBrush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 32, 29, 25))
$g.FillPath($bgBrush, $bgPath)

# рамка
$edgePen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(90, 120, 108, 84)), 6.0
$g.DrawPath($edgePen, $bgPath)

# верёвка с провисом (рисуем полилинией, чтобы концы не торчали из-за крайних точек)
$p0 = New-Object System.Drawing.PointF 70, 196
$p1 = New-Object System.Drawing.PointF 178, 330
$p2 = New-Object System.Drawing.PointF 334, 330
$p3 = New-Object System.Drawing.PointF 442, 196
$ropePen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255, 206, 194, 163)), 30.0
$ropePen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
$ropePen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
$ropePen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
$pts = New-Object 'System.Collections.Generic.List[System.Drawing.PointF]'
$steps = 48
for ($i = 0; $i -le $steps; $i++) {
    $t = 0.155 + (0.69 * $i / $steps)
    $pts.Add((BezierPoint $p0 $p1 $p2 $p3 $t))
}
$g.DrawLines($ropePen, $pts.ToArray())

# четыре бойца на верёвке
$colors = @(
    [System.Drawing.Color]::FromArgb(255, 242, 199, 71),
    [System.Drawing.Color]::FromArgb(255, 111, 168, 242),
    [System.Drawing.Color]::FromArgb(255, 230, 102, 92),
    [System.Drawing.Color]::FromArgb(255, 140, 217, 122)
)
$ts = @(0.17, 0.39, 0.61, 0.83)
$outline = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 26, 24, 20))
for ($i = 0; $i -lt 4; $i++) {
    $pt = BezierPoint $p0 $p1 $p2 $p3 $ts[$i]
    $g.FillEllipse($outline, ($pt.X - 42), ($pt.Y - 42), 84, 84)
    $brush = New-Object System.Drawing.SolidBrush $colors[$i]
    $g.FillEllipse($brush, ($pt.X - 33), ($pt.Y - 33), 66, 66)
    $brush.Dispose()
}

$g.Dispose()

# исходник 512
$bmp.Save((Join-Path $root 'icon.png'), [System.Drawing.Imaging.ImageFormat]::Png)

# многоразмерный .ico из PNG-кадров
$sizes = @(256, 128, 64, 48, 32, 16)
$frames = @()
foreach ($s in $sizes) {
    $small = New-Object System.Drawing.Bitmap $s, $s, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $sg = [System.Drawing.Graphics]::FromImage($small)
    $sg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $sg.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $sg.DrawImage($bmp, 0, 0, $s, $s)
    $sg.Dispose()
    $ms = New-Object System.IO.MemoryStream
    $small.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    $frames += ,@($s, $ms.ToArray())
    $small.Dispose()
}
$bmp.Dispose()

$icoPath = Join-Path $root 'icon.ico'
$fs = [System.IO.File]::Create($icoPath)
$bw = New-Object System.IO.BinaryWriter $fs
$bw.Write([UInt16]0)            # reserved
$bw.Write([UInt16]1)            # type: icon
$bw.Write([UInt16]$frames.Count)
$offset = 6 + 16 * $frames.Count
foreach ($f in $frames) {
    $s = [int]$f[0]
    $data = [byte[]]$f[1]
    $dim = 0
    if ($s -lt 256) { $dim = $s }
    $bw.Write([byte]$dim)
    $bw.Write([byte]$dim)
    $bw.Write([byte]0)          # palette
    $bw.Write([byte]0)          # reserved
    $bw.Write([UInt16]1)        # planes
    $bw.Write([UInt16]32)       # bitcount
    $bw.Write([UInt32]$data.Length)
    $bw.Write([UInt32]$offset)
    $offset += $data.Length
}
foreach ($f in $frames) { $bw.Write([byte[]]$f[1]) }
$bw.Flush()
$bw.Dispose()

Get-Item (Join-Path $root 'icon.png'), (Join-Path $root 'icon.ico') |
    Select-Object Name, Length
