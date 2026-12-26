import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../custom_config.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/spacing.dart';
import 'brand_module_icon.dart';

/// Exact 4-tab Material 3 bottom navigation bar for QuiteTime:
/// HOME | ROUTINES | PLACES | PROTECTION
class AppBottomNavigation extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;

  const AppBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppColors.primary(context);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.card(context),
        border: Border(
          top: BorderSide(
            color: AppColors.divider(context),
            width: 1,
          ),
        ),
      ),
      child: NavigationBar(
        selectedIndex: currentIndex.clamp(0, 3),
        onDestinationSelected: (idx) {
          HapticFeedback.selectionClick();
          onDestinationSelected(idx);
        },
        backgroundColor: Colors.transparent,
        indicatorColor: primary.withValues(alpha: isDark ? 0.22 : 0.12),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Spacing.radiusSm),
        ),
        elevation: 0,
        height: 70,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? primary : AppColors.textSecondary(context),
          );
        }),
        destinations: [
          NavigationDestination(
            icon: BrandModuleIcon(
              BrandModuleIconType.home,
              color: AppColors.textSecondary(context),
            ),
            selectedIcon: BrandModuleIcon(
              BrandModuleIconType.home,
              filled: true,
              color: primary,
            ),
            label: CustomConfig.navHomeLabel,
          ),
          NavigationDestination(
            icon: BrandModuleIcon(
              BrandModuleIconType.routines,
              color: AppColors.textSecondary(context),
            ),
            selectedIcon: BrandModuleIcon(
              BrandModuleIconType.routines,
              filled: true,
              color: primary,
            ),
            label: CustomConfig.navRoutinesLabel,
          ),
          NavigationDestination(
            icon: BrandModuleIcon(
              BrandModuleIconType.places,
              color: AppColors.textSecondary(context),
            ),
            selectedIcon: BrandModuleIcon(
              BrandModuleIconType.places,
              filled: true,
              color: primary,
            ),
            label: CustomConfig.navPlacesLabel,
          ),
          NavigationDestination(
            icon: BrandModuleIcon(
              BrandModuleIconType.protection,
              color: AppColors.textSecondary(context),
            ),
            selectedIcon: BrandModuleIcon(
              BrandModuleIconType.protection,
              filled: true,
              color: primary,
            ),
            label: CustomConfig.navProtectionLabel,
          ),
        ],
      ),
    );
  }
}
