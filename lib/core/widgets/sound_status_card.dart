import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/spacing.dart';
import 'brand_module_icon.dart';

/// Main Home hero card displaying current sound mode, active routine name,
/// plain-language reason, optional end time, and conditional "Restore Sound Now".
class SoundStatusCard extends StatelessWidget {
  final String modeCode; // NORMAL, VIBRATE, SILENT, DND
  final String? activeRoutineName;
  final String reasonText;
  final String? endTimeLabel;
  final bool showRestoreButton;
  final VoidCallback? onRestoreSound;

  const SoundStatusCard({
    super.key,
    required this.modeCode,
    this.activeRoutineName,
    required this.reasonText,
    this.endTimeLabel,
    this.showRestoreButton = false,
    this.onRestoreSound,
  });

  @override
  Widget build(BuildContext context) {
    final normalized = modeCode.toUpperCase();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final modeColor = AppColors.forSoundModeCode(normalized);

    final (BrandModuleIconType modeIcon, String modeLabel, String headline) = switch (normalized) {
      'NORMAL' => (
          BrandModuleIconType.normal,
          'Normal',
          'Your phone is Normal.',
        ),
      'VIBRATE' => (
          BrandModuleIconType.vibrate,
          'Vibrate',
          'Your phone is on Vibrate.',
        ),
      'DND' => (
          BrandModuleIconType.silent,
          'DND',
          'Do Not Disturb is active.',
        ),
      _ => (
          BrandModuleIconType.silent,
          'Silent',
          'Your phone is Silent.',
        ),
    };

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark
            ? Color.alphaBlend(modeColor.withValues(alpha: 0.14), AppColors.darkCard)
            : Color.alphaBlend(modeColor.withValues(alpha: 0.06), AppColors.lightCard),
        borderRadius: BorderRadius.circular(Spacing.radiusXl),
        border: Border.all(
          color: modeColor.withValues(alpha: isDark ? 0.42 : 0.25),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: modeColor.withValues(alpha: isDark ? 0.12 : 0.08),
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
              // Large animated sound icon badge
              AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: modeColor,
                  borderRadius: BorderRadius.circular(Spacing.radiusMd),
                  boxShadow: [
                    BoxShadow(
                      color: modeColor.withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: BrandModuleIcon(modeIcon, color: Colors.white, size: 30, filled: true),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: modeColor.withValues(alpha: isDark ? 0.26 : 0.14),
                            borderRadius: BorderRadius.circular(Spacing.radiusSm),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: modeColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                modeLabel.toUpperCase(),
                                style: TextStyle(
                                  fontFamily: AppTypography.fontFamily,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: modeColor,
                                  letterSpacing: 0.6,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      headline,
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.35,
                        color: AppColors.textPrimary(context),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (activeRoutineName != null && activeRoutineName!.isNotEmpty) ...[
            Text(
              '$activeRoutineName is active.',
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary(context),
              ),
            ),
            const SizedBox(height: 3),
          ],
          Text(
            reasonText,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 13.5,
              height: 1.4,
              color: AppColors.textSecondary(context),
            ),
          ),
          if (endTimeLabel != null && endTimeLabel!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.schedule_rounded, size: 15, color: modeColor),
                const SizedBox(width: 6),
                Text(
                  endTimeLabel!,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary(context),
                  ),
                ),
              ],
            ),
          ],
          if (showRestoreButton && onRestoreSound != null) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.soundNormal,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(Spacing.radiusSm),
                  ),
                ),
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  onRestoreSound!();
                },
                icon: const Icon(Icons.volume_up_rounded, size: 19),
                label: const Text(
                  'Restore Sound Now',
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
