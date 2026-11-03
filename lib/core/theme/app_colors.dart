import 'package:flutter/material.dart';

/// Midnight Indigo Premium Color Palette
/// Designed for SilenceSync / QuiteTime Smart Phone Silencer.
class AppColors {
  AppColors._();

  // ---------------------------------------------------------------------------
  // MIDNIGHT INDIGO - DARK MODE (PRIMARY PALETTE)
  // ---------------------------------------------------------------------------
  static const Color darkBackground = Color(0xFF0B1020);      // Main background
  static const Color darkSecondaryBg = Color(0xFF11182B);     // Secondary background
  static const Color darkCard = Color(0xFF17213A);             // Card background
  static const Color darkCardElevated = Color(0xFF1D2945);     // Elevated surface
  static const Color darkElevated = Color(0xFF1D2945);         // Elevated surface alias
  static const Color darkBorder = Color(0xFF29344D);           // Divider / border
  static const Color darkInputFill = Color(0xFF121B30);        // Input fill
  static const Color darkTextPrimary = Color(0xFFF8FAFC);      // Main text
  static const Color darkTextSecondary = Color(0xFFA6B1C5);    // Secondary text
  static const Color darkTextMuted = Color(0xFF6B7A99);        // Muted text

  // ---------------------------------------------------------------------------
  // MIDNIGHT INDIGO - LIGHT MODE
  // ---------------------------------------------------------------------------
  static const Color lightBackground = Color(0xFFF5F7FC);     // Main background
  static const Color lightSecondaryBg = Color(0xFFEDF1FA);    // Secondary background
  static const Color lightCard = Color(0xFFFFFFFF);            // Card background
  static const Color lightCardElevated = Color(0xFFFFFFFF);    // Elevated card
  static const Color lightBorder = Color(0xFFE5E9F2);          // Divider / border
  static const Color lightInputFill = Color(0xFFF0F3F9);       // Input fill
  static const Color textPrimary = Color(0xFF172033);          // Main text
  static const Color textSecondary = Color(0xFF69758B);        // Secondary text
  static const Color textMuted = Color(0xFF94A3B8);            // Muted text

  // ---------------------------------------------------------------------------
  // ACCENT COLORS (Both Themes)
  // ---------------------------------------------------------------------------
  static const Color primary = Color(0xFF7865F7);              // Primary accent (Indigo Violet)
  static const Color primaryLight = Color(0xFFA78BFA);         // Secondary accent (Soft Violet)
  static const Color primaryDark = Color(0xFF5B45E0);          // Deep Indigo
  static const Color secondary = Color(0xFFA78BFA);            // Secondary accent
  static const Color violetAccent = Color(0xFF7865F7);         // Violet accent alias
  static const Color cyanAccent = Color(0xFF38BDF8);           // Cyan accent (Modern Tech)
  static const Color infoBlue = Color(0xFF38BDF8);             // Info / Technology cyan

  // ---------------------------------------------------------------------------
  // SEMANTIC & STATUS COLORS
  // ---------------------------------------------------------------------------
  static const Color success = Color(0xFF22C55E);              // Success green
  static const Color accentGreen = Color(0xFF22C55E);          // Accent green alias
  static const Color greenLight = Color(0xFFDCFCE7);           // Light green tint
  static const Color greenDark = Color(0xFF15803D);            // Dark green
  static const Color warning = Color(0xFFF59E0B);              // Warning amber
  static const Color warningOrange = Color(0xFFF59E0B);        // Warning alias
  static const Color error = Color(0xFFEF4444);                // Error red
  static const Color errorRed = Color(0xFFEF4444);             // Error alias

  // ---------------------------------------------------------------------------
  // FUNCTIONAL / HARDWARE SOUND MODE COLORS
  // ---------------------------------------------------------------------------
  static const Color soundNormal = Color(0xFF22C55E);          // Normal ring mode (Active / Loud / Green)
  static const Color soundVibrate = Color(0xFF38BDF8);         // Vibrate mode (Cyan / Haptic)
  static const Color soundSilent = Color(0xFF7865F7);          // Silent mode (Indigo Violet / Serene)
  static const Color soundDnd = Color(0xFFEF4444);             // Do Not Disturb (Red / Strict)

  // ---------------------------------------------------------------------------
  // GRADIENTS
  // ---------------------------------------------------------------------------
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF7865F7), Color(0xFF5B45E0)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient accentGlowGradient = LinearGradient(
    colors: [Color(0xFF7865F7), Color(0xFF38BDF8)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient cardGlowDark = LinearGradient(
    colors: [Color(0xFF1D2945), Color(0xFF17213A)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
