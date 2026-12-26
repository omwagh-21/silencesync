import 'package:flutter/material.dart';
import '../../custom_config.dart';

/// Design System Spacing & Border Radius tokens – driven by [CustomConfig].
/// Corner radii: Small = 10 dp, Medium = 16 dp, Large = 22 dp.
class Spacing {
  Spacing._();

  static const double xxs = 2.0;
  static const double xs = CustomConfig.spacingExtraSmall;
  static const double sm = CustomConfig.spacingSmall;
  static const double md = CustomConfig.spacingMedium;
  static const double lg = CustomConfig.spacingLarge;
  static const double xl = CustomConfig.spacingExtraLarge;
  static const double xxl = CustomConfig.spacingSection;
  static const double xxxl = 32.0;
  static const double huge = 40.0;

  static const EdgeInsets pagePadding = EdgeInsets.symmetric(
    horizontal: CustomConfig.screenHorizontalPadding,
    vertical: CustomConfig.screenVerticalPadding,
  );
  static const EdgeInsets cardPadding = EdgeInsets.all(CustomConfig.cardInnerPadding);
  static const EdgeInsets dialogPadding = EdgeInsets.all(24.0);

  // Corner radii matching spec: Small 10, Medium 16, Large 22
  static const double radiusSm = CustomConfig.smallCornerRadius;          // 10 dp
  static const double radiusMd = CustomConfig.cardCornerRadius;           // 16 dp
  static const double radiusInput = CustomConfig.inputCornerRadius;       // 10 dp
  static const double radiusButton = CustomConfig.buttonCornerRadius;     // 10 dp
  static const double radiusLg = CustomConfig.cardCornerRadius;           // 16 dp
  static const double radiusXl = CustomConfig.largeCardCornerRadius;      // 22 dp
  static const double radiusSheet = CustomConfig.bottomSheetCornerRadius; // 22 dp
  static const double radiusFull = 999.0;

  static final BorderRadius roundedSm = BorderRadius.circular(radiusSm);
  static final BorderRadius roundedMd = BorderRadius.circular(radiusMd);
  static final BorderRadius roundedInput = BorderRadius.circular(radiusInput);
  static final BorderRadius roundedButton = BorderRadius.circular(radiusButton);
  static final BorderRadius roundedLg = BorderRadius.circular(radiusLg);
  static final BorderRadius roundedXl = BorderRadius.circular(radiusXl);
  static final BorderRadius roundedSheet = BorderRadius.circular(radiusSheet);
  static final BorderRadius roundedFull = BorderRadius.circular(radiusFull);
}
