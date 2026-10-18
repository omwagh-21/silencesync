import 'package:flutter/material.dart';

/// SilentSync Theme Colors
/// Navy-blue and violet theme with subtle green accents.
class AppColors {
  AppColors._();

  // Primary & Secondary Brand Colors
  static const Color primary = Color(0xFF4F46E5); // Indigo 600
  static const Color primaryLight = Color(0xFF6366F1); // Indigo 500
  static const Color primaryDark = Color(0xFF3730A3); // Indigo 800
  static const Color secondary = Color(0xFF6366F1); // Violet / Indigo Accent
  static const Color violetAccent = Color(0xFF7C3AED); // Deep Violet

  // Subtle Green Accents (Active / Success / Protected)
  static const Color accentGreen = Color(0xFF10B981); // Emerald 500
  static const Color greenLight = Color(0xFFD1FAE5); // Emerald 100
  static const Color greenDark = Color(0xFF047857); // Emerald 700

  // Light Theme Colors
  static const Color lightBackground = Color(0xFFF7F8FC);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE5E7EB);
  static const Color lightInputFill = Color(0xFFF3F4F6);

  // Text Colors (Light Mode)
  static const Color textPrimary = Color(0xFF171A2B);
  static const Color textSecondary = Color(0xFF777D91);
  static const Color textMuted = Color(0xFF9CA3AF);

  // Dark Theme Colors
  static const Color darkBackground = Color(0xFF10121C);
  static const Color darkCard = Color(0xFF1B1E2B);
  static const Color darkCardElevated = Color(0xFF222638);
  static const Color darkBorder = Color(0xFF2A2E42);
  static const Color darkInputFill = Color(0xFF161926);

  // Text Colors (Dark Mode)
  static const Color darkTextPrimary = Color(0xFFF9FAFB);
  static const Color darkTextSecondary = Color(0xFFA0ADC9);
  static const Color darkTextMuted = Color(0xFF6B7280);

  // Functional / Sound Mode Colors
  static const Color soundNormal = Color(0xFF4F46E5);
  static const Color soundVibrate = Color(0xFF8B5CF6);
  static const Color soundSilent = Color(0xFFEF4444);
  static const Color warningOrange = Color(0xFFF59E0B);
  static const Color errorRed = Color(0xFFEF4444);
  static const Color infoBlue = Color(0xFF3B82F6);
}
