import 'package:flutter/material.dart';
import '../../custom_config.dart';

/// Design System Spacing & Border Radius tokens – driven by [CustomConfig].
/// Corner radii: Small = 10 dp, Medium = 16 dp, Large = 22 dp.
class Spacing {
  Spacing._();

  static const double xs = CustomConfig.spacingExtraSmall;
  static const double sm = CustomConfig.spacingSmall;
  static const double md = CustomConfig.spacingMedium;
  static const double lg = CustomConfig.spacingLarge;
  static const double xl = CustomConfig.spacingExtraLarge;
  static const double xxxl = 32.0;

  static const EdgeInsets cardPadding = EdgeInsets.all(CustomConfig.cardInnerPadding);

  // Corner radii matching spec: Small 10, Medium 16, Large 22
  static const double radiusSm = CustomConfig.smallCornerRadius;          // 10 dp
  static const double radiusMd = CustomConfig.cardCornerRadius;           // 16 dp
  static const double radiusInput = CustomConfig.inputCornerRadius;       // 10 dp
  static const double radiusButton = CustomConfig.buttonCornerRadius;     // 10 dp
  static const double radiusLg = CustomConfig.cardCornerRadius;           // 16 dp
  static const double radiusXl = CustomConfig.largeCardCornerRadius;      // 22 dp
  static const double radiusSheet = CustomConfig.bottomSheetCornerRadius; // 22 dp
}
