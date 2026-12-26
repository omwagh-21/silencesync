import 'package:flutter/material.dart';
import '../../custom_config.dart';

/// A theme-adaptive Color that can be used directly as a [Color]
/// OR invoked as a function with [BuildContext] (e.g. `AppColors.textPrimary(context)`).
class ThemeColor extends Color {
  final Color darkColor;

  const ThemeColor(super.value, this.darkColor);

  ThemeColor.fromColors(Color lightColor, this.darkColor)
      : super(lightColor.toARGB32());

  Color call([BuildContext? context]) {
    if (context != null && Theme.of(context).brightness == Brightness.dark) {
      return darkColor;
    }
    return this;
  }
}

/// QuiteTime Material 3 Color System – centralized via [CustomConfig].
class AppColors {
  AppColors._();

  // ---------------------------------------------------------------------------
  // LIGHT THEME PALETTE
  // ---------------------------------------------------------------------------
  static const Color lightBackground = CustomConfig.lightBackgroundColor; // #F8FAFC
  static const Color lightSecondaryBg = Color(0xFFF1F5F9);              // Slate 100
  static const Color lightCard = CustomConfig.lightCardColor;             // #FFFFFF
  static const Color lightBorder = Color(0xFFE2E8F0);                   // Slate 200
  static const Color lightInputFill = Color(0xFFF1F5F9);                // Slate 100

  // ---------------------------------------------------------------------------
  // DARK THEME PALETTE
  // ---------------------------------------------------------------------------
  static const Color darkBackground = CustomConfig.darkBackgroundColor;   // #0B1220
  static const Color darkSecondaryBg = Color(0xFF10192B);               // Deep Slate
  static const Color darkCard = CustomConfig.darkCardColor;               // #151F30
  static const Color darkCardElevated = Color(0xFF1C2940);              // Elevated Navy
  static const Color darkElevated = Color(0xFF1C2940);
  static const Color darkBorder = Color(0xFF243248);                    // Crisp Dark Hairline
  static const Color darkInputFill = Color(0xFF0F1829);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
  static const Color darkTextMuted = Color(0xFF64748B);

  // ---------------------------------------------------------------------------
  // THEME-ADAPTIVE COLORS
  // ---------------------------------------------------------------------------
  static const ThemeColor textPrimary = ThemeColor(0xFF0F172A, darkTextPrimary);
  static const ThemeColor textSecondary = ThemeColor(0xFF475569, darkTextSecondary);
  static const ThemeColor textMuted = ThemeColor(0xFF64748B, darkTextMuted);
  static const ThemeColor mutedText = textMuted;

  static final ThemeColor background = ThemeColor.fromColors(lightBackground, darkBackground);
  static const ThemeColor secondaryBackground = ThemeColor(0xFFF1F5F9, darkSecondaryBg);
  static final ThemeColor card = ThemeColor.fromColors(lightCard, darkCard);
  static const ThemeColor divider = ThemeColor(0xFFE2E8F0, darkBorder);
  static const ThemeColor border = divider;
  static const ThemeColor inputFill = ThemeColor(0xFFF1F5F9, darkInputFill);

  // ---------------------------------------------------------------------------
  // BRAND & ACCENT COLORS
  // ---------------------------------------------------------------------------
  static const Color darkPrimary = CustomConfig.darkPrimaryColor;
  static const Color secondary = CustomConfig.secondaryColor;

  static final ThemeColor primary = ThemeColor.fromColors(CustomConfig.primaryColor, darkPrimary);

  // ---------------------------------------------------------------------------
  // SEMANTIC COLORS
  // ---------------------------------------------------------------------------
  static const Color success = CustomConfig.successColor;       // #16A34A
  static const Color accentGreen = CustomConfig.successColor;
  static const Color warning = CustomConfig.warningColor;       // #D97706
  static const Color error = CustomConfig.errorColor;           // #DC2626

  // ---------------------------------------------------------------------------
  // SOUND MODE COLORS
  // ---------------------------------------------------------------------------
  static const Color soundNormal = CustomConfig.soundNormalColor;   // #16A34A
  static const Color soundVibrate = CustomConfig.soundVibrateColor; // #D97706
  static const Color soundSilent = CustomConfig.soundSilentColor;   // #DC2626

  static Color forSoundModeCode(String code) {
    switch (code.toUpperCase()) {
      case 'NORMAL':
        return soundNormal;
      case 'VIBRATE':
        return soundVibrate;
      case 'DND':
      case 'SILENT':
      default:
        return soundSilent;
    }
  }

  // ---------------------------------------------------------------------------
  // GRADIENTS (kept minimal & clean)
  // ---------------------------------------------------------------------------
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [CustomConfig.primaryColor, CustomConfig.primaryDarkColor],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
