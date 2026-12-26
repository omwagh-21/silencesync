import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/spacing.dart';
import '../../../time_rules/domain/models/time_schedule.dart';

class SoundModeToggleGroup extends StatelessWidget {
  final String currentMode; // 'NORMAL', 'VIBRATE', 'SILENT', 'DND'
  final bool isDndGranted;
  final ValueChanged<SilenceMode> onSelectSilenceMode;
  final VoidCallback onSelectNormalMode;
  final VoidCallback onRequestDnd;

  const SoundModeToggleGroup({
    super.key,
    required this.currentMode,
    required this.isDndGranted,
    required this.onSelectSilenceMode,
    required this.onSelectNormalMode,
    required this.onRequestDnd,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final normalized = currentMode.toUpperCase();
    final isNormal = normalized == 'NORMAL';
    final isVibrate = normalized == 'VIBRATE';
    final isSilent = normalized == 'SILENT' || normalized == 'DND';
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x22000000) : const Color(0x06182230),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: primaryAccent.withValues(alpha: isDark ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(Spacing.radiusSm),
                ),
                child: Icon(
                  Icons.tune_rounded,
                  color: primaryAccent,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Manual Sound Control',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'Direct hardware audio profile override',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isDndGranted)
                GestureDetector(
                  onTap: onRequestDnd,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(Spacing.radiusSm),
                      border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 14),
                        SizedBox(width: 4),
                        Text(
                          'DND Needed',
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            color: AppColors.warning,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),

          // Three sound mode option buttons
          Row(
            children: [
              Expanded(
                child: _LargeSoundOptionButton(
                  title: 'Normal',
                  subtitle: 'Rings & alerts',
                  icon: Icons.notifications_active_rounded,
                  isSelected: isNormal,
                  activeColor: AppColors.soundNormal,
                  onTap: onSelectNormalMode,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _LargeSoundOptionButton(
                  title: 'Vibrate',
                  subtitle: 'Haptic alerts',
                  icon: Icons.vibration_rounded,
                  isSelected: isVibrate,
                  activeColor: AppColors.soundVibrate,
                  onTap: () => onSelectSilenceMode(SilenceMode.vibrate),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _LargeSoundOptionButton(
                  title: 'Silent',
                  subtitle: 'Mute calls',
                  icon: Icons.volume_off_rounded,
                  isSelected: isSilent,
                  activeColor: isDark ? AppColors.darkPrimary : AppColors.soundSilent,
                  onTap: () {
                    if (!isDndGranted) {
                      onRequestDnd();
                    } else {
                      onSelectSilenceMode(SilenceMode.silent);
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LargeSoundOptionButton extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;

  const _LargeSoundOptionButton({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: isSelected
            ? activeColor
            : (isDark ? AppColors.darkInputFill : AppColors.lightInputFill),
        borderRadius: BorderRadius.circular(Spacing.radiusMd),
        border: Border.all(
          color: isSelected
              ? Colors.transparent
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          width: 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: activeColor.withValues(alpha: 0.25),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(Spacing.radiusMd),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.22)
                        : activeColor.withValues(alpha: 0.12),
                  ),
                  child: Icon(
                    icon,
                    color: isSelected ? Colors.white : activeColor,
                    size: 19,
                  ),
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      color: isSelected
                          ? Colors.white
                          : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      fontSize: 13,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.85)
                        : (isDark ? AppColors.darkTextMuted : AppColors.textSecondary),
                    fontSize: 10,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
