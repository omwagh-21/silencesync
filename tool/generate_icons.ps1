Add-Type -AssemblyName System.Drawing

$logoPath = Resolve-Path "assets/images/silencesync_heritage_refresh.png"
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

# Keep platform-bundled icon families in sync without changing the original
# artwork. Each existing slot supplies its required output dimensions.
function Save-ResizedLogo([string]$path, [bool]$opaqueBackground = $false) {
    $existing = [System.Drawing.Image]::FromFile($path)
    $width = $existing.Width
    $height = $existing.Height
    $existing.Dispose()

    $target = New-Object System.Drawing.Bitmap $width, $height
    $targetG = [System.Drawing.Graphics]::FromImage($target)
    $targetG.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $targetG.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $targetG.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $targetG.Clear($(if ($opaqueBackground) { [System.Drawing.Color]::FromArgb(255, 7, 30, 58) } else { [System.Drawing.Color]::Transparent }))
    $targetG.DrawImage($src, 0, 0, $width, $height)
    $targetG.Dispose()
    $target.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
    $target.Dispose()
}

$platformIconDirectories = @(
    "ios/Runner/Assets.xcassets/AppIcon.appiconset",
    "macos/Runner/Assets.xcassets/AppIcon.appiconset",
    "web/icons"
)
foreach ($directory in $platformIconDirectories) {
    if (Test-Path $directory) {
        Get-ChildItem -Path $directory -Filter "*.png" -File | ForEach-Object {
            Save-ResizedLogo $_.FullName ($directory -like "ios/*")
        }
        Write-Host "Updated PNG icons in $directory"
    }
}
if (Test-Path "web/favicon.png") {
    Save-ResizedLogo (Resolve-Path "web/favicon.png")
    Write-Host "Updated web/favicon.png"
}

if (Test-Path "windows/runner/resources") {
    $windowsBitmap = New-Object System.Drawing.Bitmap 256, 256
    $windowsG = [System.Drawing.Graphics]::FromImage($windowsBitmap)
    $windowsG.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $windowsG.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $windowsG.DrawImage($src, 0, 0, 256, 256)
    $windowsG.Dispose()
    $windowsIcon = [System.Drawing.Icon]::FromHandle($windowsBitmap.GetHicon())
    $windowsStream = [System.IO.File]::Open("windows/runner/resources/app_icon.ico", [System.IO.FileMode]::Create)
    $windowsIcon.Save($windowsStream)
    $windowsStream.Dispose()
    $windowsIcon.Dispose()
    $windowsBitmap.Dispose()
    Write-Host "Updated windows/runner/resources/app_icon.ico"
}

$src.Dispose()
Write-Host "Done!"

