import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../custom_config.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/spacing.dart';

/// Dedicated Home card for Flip-to-Silence.
/// Directly reads & writes the single shared EmergencyCallsRepository preference
/// and native FlipToSilenceManager sensor service.
class FlipSilenceCard extends StatelessWidget {
  final bool isEnabled;
  final bool isCurrentlyFlipped;
  final String behaviorLabel; // 'Silent' or 'Vibrate'
  final bool hapticFeedbackEnabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onOpenSettings;

  const FlipSilenceCard({
    super.key,
    required this.isEnabled,
    required this.isCurrentlyFlipped,
    required this.behaviorLabel,
    required this.hapticFeedbackEnabled,
    required this.onToggle,
    this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppColors.primary(context);
    final accent = isCurrentlyFlipped ? AppColors.soundSilent : primary;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card(context),
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        border: Border.all(
          color: isEnabled
              ? accent.withValues(alpha: isDark ? 0.45 : 0.28)
              : AppColors.divider(context),
          width: isEnabled ? 1.2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Phone face-down illustration badge
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isEnabled
                      ? accent.withValues(alpha: isDark ? 0.20 : 0.10)
                      : AppColors.secondaryBackground(context),
                  borderRadius: BorderRadius.circular(Spacing.radiusSm),
                ),
                child: CustomPaint(
                  painter: _FlipPhoneIllustrationPainter(
                    color: isEnabled ? accent : AppColors.textMuted(context),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            CustomConfig.flipToSilenceTitle,
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary(context),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isCurrentlyFlipped && isEnabled) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.soundSilent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'FACE DOWN',
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.soundSilent,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      CustomConfig.flipToSilenceSubtitle,
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 12.5,
                        height: 1.35,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Switch.adaptive(
                key: const Key('home_flip_to_silence_switch'),
                value: isEnabled,
                activeTrackColor: primary,
                onChanged: (val) {
                  HapticFeedback.selectionClick();
                  onToggle(val);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.secondaryBackground(context),
              borderRadius: BorderRadius.circular(Spacing.radiusSm),
            ),
            child: Row(
              children: [
                if (isEnabled) ...[
                  _InfoPill(
                    icon: behaviorLabel.toLowerCase() == 'vibrate'
                        ? Icons.vibration_rounded
                        : Icons.volume_off_rounded,
                    label: behaviorLabel,
                    color: behaviorLabel.toLowerCase() == 'vibrate'
                        ? AppColors.soundVibrate
                        : AppColors.soundSilent,
                  ),
                  const SizedBox(width: 8),
                  _InfoPill(
                    icon: Icons.touch_app_rounded,
                    label: hapticFeedbackEnabled ? 'Haptic on' : 'Haptic off',
                    color: AppColors.secondary,
                  ),
                  const Spacer(),
                ] else ...[
                  Icon(
                    Icons.sensors_off_rounded,
                    size: 15,
                    color: AppColors.textMuted(context),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Face-down detection is inactive.',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        fontSize: 12,
                        color: AppColors.textSecondary(context),
                      ),
                    ),
                  ),
                ],
                if (onOpenSettings != null)
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: onOpenSettings,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.tune_rounded, size: 15, color: primary),
                          const SizedBox(width: 4),
                          Text(
                            'Configure',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary(context),
          ),
        ),
      ],
    );
  }
}

/// Minimalist vector illustration depicting a phone turning face-down onto a surface.
class _FlipPhoneIllustrationPainter extends CustomPainter {
  final Color color;

  const _FlipPhoneIllustrationPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 48.0;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Table surface line
    canvas.drawLine(Offset(10 * s, 35 * s), Offset(38 * s, 35 * s), stroke);

    // Phone resting flat face-down
    final phone = RRect.fromRectAndRadius(
      Rect.fromLTWH(13 * s, 27 * s, 22 * s, 5.5 * s),
      Radius.circular(2.2 * s),
    );
    canvas.drawRRect(
      phone,
      Paint()
        ..color = color.withValues(alpha: 0.18)
        ..style = PaintingStyle.fill,
    );
    canvas.drawRRect(phone, stroke);

    // Curved flip arrow above the phone
    final arcRect = Rect.fromCenter(
      center: Offset(24 * s, 22 * s),
      width: 20 * s,
      height: 15 * s,
    );
    canvas.drawArc(arcRect, -2.5, 2.05, false, stroke);

    // Arrowhead pointing down on the right side
    final arrow = Path()
      ..moveTo(31.5 * s, 14.5 * s)
      ..lineTo(33.5 * s, 18.8 * s)
      ..lineTo(29.0 * s, 18.2 * s);
    canvas.drawPath(arrow, stroke);
  }

  @override
  bool shouldRepaint(covariant _FlipPhoneIllustrationPainter oldDelegate) =>
      oldDelegate.color != color;
}
