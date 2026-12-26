import 'package:flutter/material.dart';
import '../../custom_config.dart';

/// A typography style that can be used directly as a [TextStyle]
/// OR invoked as a function with [BuildContext] (e.g. `AppTypography.titleMedium(context)`).
class AppTextStyle extends TextStyle {
  const AppTextStyle({
    super.inherit = true,
    super.color,
    super.backgroundColor,
    super.fontSize,
    super.fontWeight,
    super.fontStyle,
    super.letterSpacing,
    super.wordSpacing,
    super.textBaseline,
    super.height,
    super.leadingDistribution,
    super.locale,
    super.foreground,
    super.background,
    super.shadows,
    super.fontFeatures,
    super.fontVariations,
    super.decoration,
    super.decorationColor,
    super.decorationStyle,
    super.decorationThickness,
    super.debugLabel,
    super.fontFamily = CustomConfig.fontFamily,
    super.fontFamilyFallback = CustomConfig.fontFamilyFallback,
    super.package,
    super.overflow,
  });

  TextStyle call([BuildContext? context]) => this;
}

/// Typography System for QuiteTime – driven by [CustomConfig].
/// Uses [CustomConfig.fontFamily] with exact typographic scale and consistent weights.
class AppTypography {
  AppTypography._();

  static const String fontFamily = CustomConfig.fontFamily;
  static const List<String> fontFamilyFallback = CustomConfig.fontFamilyFallback;

  /// Main screen headings: 28 px, SemiBold.
  static const AppTextStyle displayLarge = AppTextStyle(
    fontSize: CustomConfig.displayFontSize,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.5,
    height: 1.2,
  );

  /// Section headings: 19 px, SemiBold.
  static const AppTextStyle headlineMedium = AppTextStyle(
    fontSize: CustomConfig.sectionTitleFontSize,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.3,
    height: 1.3,
  );

  /// Section headings variant: 18 px, SemiBold.
  static const AppTextStyle titleLarge = AppTextStyle(
    fontSize: CustomConfig.titleLargeFontSize,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.2,
    height: 1.3,
  );

  /// Card titles: 16 px, SemiBold.
  static const AppTextStyle titleMedium = AppTextStyle(
    fontSize: CustomConfig.cardTitleFontSize,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.15,
    height: 1.35,
  );

  /// Card titles medium: 15 px, Medium.
  static const AppTextStyle titleSmall = AppTextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.1,
    height: 1.35,
  );

  /// Body text: 14.5 px, Regular.
  static const AppTextStyle bodyLarge = AppTextStyle(
    fontSize: CustomConfig.bodyFontSize,
    fontWeight: FontWeight.w400,
    height: 1.45,
  );

  /// Supporting text: 13 px, Regular.
  static const AppTextStyle bodyMedium = AppTextStyle(
    fontSize: CustomConfig.bodyMediumFontSize,
    fontWeight: FontWeight.w400,
    height: 1.4,
  );

  /// Small supporting text: 12 px, Regular.
  static const AppTextStyle bodySmall = AppTextStyle(
    fontSize: CustomConfig.captionFontSize,
    fontWeight: FontWeight.w400,
    height: 1.35,
  );

  /// Label large: 14.5 px, SemiBold.
  static const AppTextStyle labelLarge = AppTextStyle(
    fontSize: CustomConfig.buttonFontSize,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
  );

  /// Small labels: 11.5 px, Medium.
  static const AppTextStyle labelSmall = AppTextStyle(
    fontSize: CustomConfig.smallLabelFontSize,
    fontWeight: FontWeight.w500,
    letterSpacing: 0.2,
  );

  // Aliases used in screens
  static const AppTextStyle sectionHeader = headlineMedium;
  static const AppTextStyle body = bodyLarge;
}
