import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/spacing.dart';

/// Reusable SilenceMode selector segment chips (Normal, Vibrate, Silent, DND).
class AppModeSelector extends StatelessWidget {
  final String selectedMode; // 'NORMAL', 'VIBRATE', 'SILENT', 'DND'
  final ValueChanged<String> onModeChanged;
  final bool showDnd;

  const AppModeSelector({
    super.key,
    required this.selectedMode,
    required this.onModeChanged,
    this.showDnd = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final modes = [
      {'code': 'SILENT', 'label': 'Silent', 'icon': Icons.volume_off_rounded, 'color': AppColors.soundSilent},
      {'code': 'VIBRATE', 'label': 'Vibrate', 'icon': Icons.vibration_rounded, 'color': AppColors.soundVibrate},
      {'code': 'NORMAL', 'label': 'Normal', 'icon': Icons.notifications_active_rounded, 'color': AppColors.soundNormal},
      if (showDnd)
        {'code': 'DND', 'label': 'DND', 'icon': Icons.do_not_disturb_on_rounded, 'color': AppColors.soundDnd},
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkInputFill : AppColors.lightInputFill,
        borderRadius: BorderRadius.circular(Spacing.radiusMd),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      child: Row(
        children: modes.map((m) {
          final isSelected = selectedMode.toUpperCase() == m['code'];
          final activeColor = m['color'] as Color;

          return Expanded(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                onModeChanged(m['code'] as String);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? activeColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(Spacing.radiusSm),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: activeColor.withValues(alpha: 0.25),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      m['icon'] as IconData,
                      size: 15,
                      color: isSelected
                          ? Colors.white
                          : (isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      m['label'] as String,
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected
                            ? Colors.white
                            : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
