Add-Type -AssemblyName System.Drawing

$logoPath = Resolve-Path "assets/images/silencesync_logo.png"
$src = [System.Drawing.Image]::FromFile($logoPath)
Write-Host "Source: $($src.Width)x$($src.Height)"

$sizes = @{
    "mipmap-mdpi" = 48
    "mipmap-hdpi" = 72
    "mipmap-xhdpi" = 96
    "mipmap-xxhdpi" = 144
    "mipmap-xxxhdpi" = 192
}

foreach ($folder in $sizes.Keys) {
    $size = $sizes[$folder]
    $destDir = "android/app/src/main/res/$folder"
    if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir -Force | Out-Null }

    $bmp = New-Object System.Drawing.Bitmap $size, $size
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.DrawImage($src, 0, 0, $size, $size)
    $g.Dispose()

    $bmp.Save("$destDir/ic_launcher.png", [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Save("$destDir/ic_launcher_round.png", [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "Generated $folder/ic_launcher.png ($size x $size)"
}

# Adaptive icon foreground (432x432 with 270x270 centered content)
$fgDir = "android/app/src/main/res/drawable"
if (-not (Test-Path $fgDir)) { New-Item -ItemType Directory -Path $fgDir -Force | Out-Null }
$fgBmp = New-Object System.Drawing.Bitmap 432, 432
$fgG = [System.Drawing.Graphics]::FromImage($fgBmp)
$fgG.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$fgG.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$fgG.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$fgG.Clear([System.Drawing.Color]::Transparent)
$offset = (432 - 270) / 2
$fgG.DrawImage($src, $offset, $offset, 270, 270)
$fgG.Dispose()
$fgBmp.Save("$fgDir/ic_launcher_foreground.png", [System.Drawing.Imaging.ImageFormat]::Png)
$fgBmp.Dispose()
Write-Host "Generated drawable/ic_launcher_foreground.png (432x432)"

$src.Dispose()
Write-Host "Done!"

