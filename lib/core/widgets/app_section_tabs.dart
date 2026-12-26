import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Descriptor for a single item inside [AppSectionTabs].
class AppSectionTabItem<T> {
  final T value;
  final String label;
  final IconData? icon;
  final int badgeCount;

  const AppSectionTabItem({
    required this.value,
    required this.label,
    this.icon,
    this.badgeCount = 0,
  });
}

/// Clean underline tab bar for switching internal sections inside a module
/// (e.g. Schedules / Meetings in Routines, Callers / Safety / History in Protection).
///
/// Replaces boxy pill/segmented rectangles with an open hairline bar and a
/// smoothly sliding accent indicator.
class AppSectionTabs<T> extends StatelessWidget {
  final List<AppSectionTabItem<T>> items;
  final T selectedValue;
  final ValueChanged<T> onChanged;
  final EdgeInsetsGeometry padding;

  const AppSectionTabs({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    final primary = AppColors.primary(context);
    final dividerColor = AppColors.divider(context);
    final selectedIndex = items.indexWhere((e) => e.value == selectedValue);
    final activeIndex = selectedIndex < 0 ? 0 : selectedIndex;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: padding,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final count = items.length;
              final slotWidth = constraints.maxWidth / count;
              final indicatorWidth = (slotWidth - 20).clamp(32.0, slotWidth);
              final indicatorLeft =
                  activeIndex * slotWidth + (slotWidth - indicatorWidth) / 2;

              return Stack(
                children: [
                  Row(
                    children: [
                      for (final item in items)
                        Expanded(
                          child: _TabButton(
                            icon: item.icon,
                            label: item.label,
                            badgeCount: item.badgeCount,
                            isSelected: item.value == items[activeIndex].value,
                            primaryColor: primary,
                            onTap: () {
                              if (item.value != selectedValue) {
                                HapticFeedback.selectionClick();
                                onChanged(item.value);
                              }
                            },
                          ),
                        ),
                    ],
                  ),
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    left: indicatorLeft,
                    bottom: 0,
                    child: Container(
                      width: indicatorWidth,
                      height: 2.5,
                      decoration: BoxDecoration(
                        color: primary,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        Container(
          height: 1,
          width: double.infinity,
          color: dividerColor,
        ),
      ],
    );
  }
}

class _TabButton extends StatelessWidget {
  final IconData? icon;
  final String label;
  final int badgeCount;
  final bool isSelected;
  final Color primaryColor;
  final VoidCallback onTap;

  const _TabButton({
    this.icon,
    required this.label,
    required this.badgeCount,
    required this.isSelected,
    required this.primaryColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? primaryColor : AppColors.textSecondary(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
        splashColor: primaryColor.withValues(alpha: 0.08),
        highlightColor: primaryColor.withValues(alpha: 0.04),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 17, color: color),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 13.5,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: color,
                  ),
                ),
                if (badgeCount > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? primaryColor
                          : primaryColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badgeCount > 99 ? '99+' : '$badgeCount',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: isSelected ? Colors.white : primaryColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
