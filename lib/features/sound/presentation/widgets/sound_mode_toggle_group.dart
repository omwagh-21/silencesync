import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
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

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x1F000000) : const Color(0x0817213A),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.tune_rounded,
                  color: AppColors.primary,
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
                        color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 15.5,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'Direct hardware audio profile override',
                      style: TextStyle(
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
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706), size: 14),
                        SizedBox(width: 4),
                        Text(
                          'DND Needed',
                          style: TextStyle(
                            color: Color(0xFFB45309),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          // Three large toggle buttons
          Row(
            children: [
              Expanded(
                child: _LargeSoundOptionButton(
                  title: 'Normal',
                  subtitle: 'Rings & alerts',
                  icon: Icons.notifications_active_rounded,
                  isSelected: isNormal,
                  activeColor: AppColors.soundNormal,
                  activeGradient: const [Color(0xFF22C55E), Color(0xFF16A34A)],
                  onTap: onSelectNormalMode,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _LargeSoundOptionButton(
                  title: 'Vibrate',
                  subtitle: 'Haptic alerts',
                  icon: Icons.vibration_rounded,
                  isSelected: isVibrate,
                  activeColor: AppColors.soundVibrate,
                  activeGradient: const [Color(0xFF38BDF8), Color(0xFF0284C7)],
                  onTap: () => onSelectSilenceMode(SilenceMode.vibrate),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _LargeSoundOptionButton(
                  title: 'Silent',
                  subtitle: 'Mute calls',
                  icon: Icons.volume_off_rounded,
                  isSelected: isSilent,
                  activeColor: AppColors.soundSilent,
                  activeGradient: const [Color(0xFF7865F7), Color(0xFF5B45E0)],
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
  final List<Color> activeGradient;
  final VoidCallback onTap;

  const _LargeSoundOptionButton({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.activeColor,
    required this.activeGradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return RepaintBoundary(
      child: AnimatedScale(
        scale: isSelected ? 1.03 : 1.0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(
                    colors: activeGradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isSelected
                ? null
                : (isDark ? AppColors.darkInputFill : const Color(0xFFF8FAFC)),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected
                  ? Colors.transparent
                  : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
              width: 1.5,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: activeColor.withValues(alpha: 0.35),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : const [
                    BoxShadow(
                      color: Color(0x04000000),
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    scale: isSelected ? 1.10 : 1.0,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutBack,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected
                            ? Colors.white.withValues(alpha: 0.22)
                            : activeColor.withValues(alpha: 0.12),
                      ),
                      child: Icon(
                        icon,
                        color: isSelected ? Colors.white : activeColor,
                        size: 20,
                      ),
                    ),
                  ),
                const SizedBox(height: 9),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    style: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.85)
                        : (isDark ? AppColors.darkTextMuted : AppColors.textSecondary),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (isSelected) ...[
                  const SizedBox(height: 5),
                  Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  ),
);
}
}
