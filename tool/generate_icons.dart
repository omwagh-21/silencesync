import 'dart:io';
import 'package:image/image.dart' as img;

void main() {
  final logoFile = File('assets/images/silencesync_heritage_refresh.png');
  if (!logoFile.existsSync()) {
    print('Error: assets/images/silencesync_heritage_refresh.png not found!');
    return;
  }

  final bytes = logoFile.readAsBytesSync();
  final src = img.decodePng(bytes);
  if (src == null) {
    print('Error: Could not decode silencesync_heritage_refresh.png!');
    return;
  }

  print('Decoded source logo: ${src.width}x${src.height}');

  // Density sizes for standard legacy launcher icon (48dp base)
  final iconSizes = {
    'mipmap-mdpi': 48,
    'mipmap-hdpi': 72,
    'mipmap-xhdpi': 96,
    'mipmap-xxhdpi': 144,
    'mipmap-xxxhdpi': 192,
  };

  // Density sizes for adaptive icon foreground (108dp base)
  final adaptiveFgSizes = {
    'mipmap-mdpi': 108,
    'mipmap-hdpi': 162,
    'mipmap-xhdpi': 216,
    'mipmap-xxhdpi': 324,
    'mipmap-xxxhdpi': 432,
  };

  final bgHex = img.ColorUint8.rgba(7, 30, 58, 255); // #071E3A

  // 1. Generate legacy icons (full composite with background so it always renders crisp)
  for (final entry in iconSizes.entries) {
    final folder = entry.key;
    final size = entry.value;
    final dir = Directory('android/app/src/main/res/$folder');
    if (!dir.existsSync()) dir.createSync(recursive: true);

    // Composite on background
    final composite = img.Image(width: size, height: size);
    img.fill(composite, color: bgHex);

    // Scale source to fit with slight padding
    final iconPadding = (size * 0.12).round();
    final innerSize = size - (iconPadding * 2);
    final scaledSrc = img.copyResize(src, width: innerSize, height: innerSize, interpolation: img.Interpolation.linear);

    img.compositeImage(composite, scaledSrc, dstX: iconPadding, dstY: iconPadding);

    // Save ic_launcher.png
    final launcherPng = img.encodePng(composite);
    File('${dir.path}/ic_launcher.png').writeAsBytesSync(launcherPng);
    File('${dir.path}/ic_launcher_round.png').writeAsBytesSync(launcherPng);
    print('Generated $folder/ic_launcher.png ($size x $size)');
  }

  // 2. Generate adaptive icon foregrounds (transparent 108dp canvas with safe zone center)
  for (final entry in adaptiveFgSizes.entries) {
    final folder = entry.key;
    final canvasSize = entry.value;
    final dir = Directory('android/app/src/main/res/$folder');
    if (!dir.existsSync()) dir.createSync(recursive: true);

    final fgCanvas = img.Image(width: canvasSize, height: canvasSize);
    img.fill(fgCanvas, color: img.ColorUint8.rgba(0, 0, 0, 0)); // transparent

    // Safe zone is 66% of the canvas in Android adaptive icons
    final safeSize = (canvasSize * 0.66).round();
    final offset = ((canvasSize - safeSize) / 2).round();

    final scaledLogo = img.copyResize(src, width: safeSize, height: safeSize, interpolation: img.Interpolation.linear);
    img.compositeImage(fgCanvas, scaledLogo, dstX: offset, dstY: offset);

    final fgPng = img.encodePng(fgCanvas);
    File('${dir.path}/ic_launcher_foreground.png').writeAsBytesSync(fgPng);

    // Also write highest resolution to drawable/
    if (folder == 'mipmap-xxxhdpi') {
      final drawableDir = Directory('android/app/src/main/res/drawable');
      if (!drawableDir.existsSync()) drawableDir.createSync(recursive: true);
      File('${drawableDir.path}/ic_launcher_foreground.png').writeAsBytesSync(fgPng);
    }

    print('Generated $folder/ic_launcher_foreground.png ($canvasSize x $canvasSize)');
  }

  print('All Android launcher icons generated successfully!');
}

