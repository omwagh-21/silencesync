// lib/core/theme/app_card.dart
import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'spacing.dart';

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
    final border = isActive && accentColor != null
        ? Border.all(color: accentColor!.withValues(alpha: 0.7), width: 1.5)
        : Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          );

    final shadowColor = isActive && accentColor != null
        ? accentColor!.withValues(alpha: 0.18)
        : (isDark ? const Color(0x33000000) : const Color(0x0A0B1020));

    return Container(
      margin: const EdgeInsets.only(bottom: Spacing.md),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(effectiveRadius),
        border: border,
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: isActive ? 18 : 12,
            offset: const Offset(0, 4),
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
