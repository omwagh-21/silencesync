Add-Type -AssemblyName System.Drawing

$outputPath = Join-Path $PSScriptRoot "..\assets\images\silencesync_heritage_refresh.png"
New-Item -ItemType Directory -Force -Path (Split-Path $outputPath -Parent) | Out-Null

function New-RoundedRectanglePath([float]$x, [float]$y, [float]$width, [float]$height, [float]$radius) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    $diameter = $radius * 2
    $path.AddArc($x, $y, $diameter, $diameter, 180, 90)
    $path.AddArc($x + $width - $diameter, $y, $diameter, $diameter, 270, 90)
    $path.AddArc($x + $width - $diameter, $y + $height - $diameter, $diameter, $diameter, 0, 90)
    $path.AddArc($x, $y + $height - $diameter, $diameter, $diameter, 90, 90)
    $path.CloseFigure()
    return $path
}

function New-RoundPen([System.Drawing.Color]$color, [float]$width) {
    $pen = New-Object System.Drawing.Pen $color, $width
    $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
    $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
    return $pen
}

$canvas = New-Object System.Drawing.Bitmap 1024, 1024
$g = [System.Drawing.Graphics]::FromImage($canvas)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

$navy = [System.Drawing.Color]::FromArgb(255, 7, 30, 58)
$blue = [System.Drawing.Color]::FromArgb(255, 15, 76, 129)
$aqua = [System.Drawing.Color]::FromArgb(255, 20, 184, 166)
$mint = [System.Drawing.Color]::FromArgb(255, 191, 251, 244)

# The familiar navy rounded-square is retained, while the content becomes much
# simpler: scheduled time, phone, and a decisive silence gesture.
$background = New-RoundedRectanglePath 0 0 1024 1024 224
$backgroundBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush (
    [System.Drawing.Point]::new(72, 48), [System.Drawing.Point]::new(952, 976), $blue, $navy
)
$g.FillPath($backgroundBrush, $background)

# Center the combined phone + clock mark on the 1024x1024 canvas
# (raw bounds X=[289..876], Y=[132..851] -> center (582.5, 491.5)).
$g.TranslateTransform(-70.5, 20.5)

$phonePen = New-RoundPen $aqua 54
$phonePath = New-Object System.Drawing.Drawing2D.GraphicsPath
$phonePath.AddArc(316, 198, 68, 68, 180, 90)
$phonePath.AddLine(350, 198, 568, 198)
$phonePath.StartFigure()
$phonePath.AddLine(316, 266, 316, 742)
$phonePath.AddArc(316, 742, 82, 82, 180, 90)
$phonePath.AddLine(357, 824, 714, 824)
$phonePath.AddArc(714, 742, 82, 82, 90, 90)
$phonePath.AddLine(796, 742, 796, 476)
$g.DrawPath($phonePen, $phonePath)
$g.FillEllipse((New-Object System.Drawing.SolidBrush $mint), 488, 752, 48, 48)

# Bell silhouette and mute line.
$bellBrush = New-Object System.Drawing.SolidBrush $aqua
$bell = New-Object System.Drawing.Drawing2D.GraphicsPath
$bell.AddArc(434, 440, 156, 156, 180, 180)
$bell.AddLine(590, 518, 590, 576)
$bell.AddLine(616, 614, 408, 614)
$bell.AddLine(434, 576, 434, 518)
$bell.CloseFigure()
$g.FillPath($bellBrush, $bell)
$g.FillEllipse($bellBrush, 488, 614, 48, 38)
$g.DrawLine((New-RoundPen $mint 44), 392, 422, 638, 668)

# The clock badge preserves the schedule cue of the previous icon.
$clockPen = New-RoundPen $aqua 36
$g.FillEllipse((New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 10, 49, 88))), 554, 150, 304, 304)
$g.DrawEllipse($clockPen, 554, 150, 304, 304)
$handPen = New-RoundPen $mint 32
$g.DrawLine($handPen, 706, 222, 706, 302)
$g.DrawLine($handPen, 706, 302, 766, 338)
$g.FillEllipse((New-Object System.Drawing.SolidBrush $mint), 690, 286, 32, 32)

$canvas.Save($outputPath, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose()
$canvas.Dispose()
Write-Host "Generated $outputPath"
