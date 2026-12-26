import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'spacing.dart';

/// AppCard: Clean minimalist card surface with subtle hairline border and refined shadow.
class AppCard extends StatelessWidget {
  final Widget child;
  final bool isActive;
  final Color? accentColor;
  final bool isDark;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final double? borderRadius;

  const AppCard({
    super.key,
    required this.child,
    this.isActive = false,
    this.accentColor,
    required this.isDark,
    this.onTap,
    this.padding,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = borderRadius ?? Spacing.radiusLg;
    final primaryColor = accentColor ?? (isDark ? AppColors.darkPrimary : AppColors.primary);

    final border = isActive
        ? Border.all(color: primaryColor.withValues(alpha: 0.6), width: 1.5)
        : Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          );

    final shadowColor = isActive
        ? primaryColor.withValues(alpha: isDark ? 0.20 : 0.12)
        : (isDark ? const Color(0x24000000) : const Color(0x06182230));

    return Container(
      margin: const EdgeInsets.only(bottom: Spacing.md),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(effectiveRadius),
        border: border,
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: isActive ? 14 : 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(effectiveRadius),
          onTap: onTap,
          child: Padding(
            padding: padding ?? Spacing.cardPadding,
            child: child,
          ),
        ),
      ),
    );
  }
}
