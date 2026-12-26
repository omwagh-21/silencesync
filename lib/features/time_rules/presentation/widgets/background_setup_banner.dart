import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/spacing.dart';
import '../../data/schedule_repository.dart';

class BackgroundSetupBanner extends StatelessWidget {
  final ScheduleRepository repository;

  const BackgroundSetupBanner({
    super.key,
    required this.repository,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final status = repository.reliabilityStatus;
    final isFullyReady = status.isFullyConfigured;

    if (isFullyReady) {
      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: isDark ? 0.18 : 0.10),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.shield_rounded, color: AppColors.success, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Background Protection Active',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'Routines trigger reliably when screen is locked.',
                    style: TextStyle(
                      fontFamily: AppTypography.fontFamily,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: isDark ? 0.18 : 0.10),
                borderRadius: BorderRadius.circular(Spacing.radiusSm),
              ),
              child: const Text(
                'ACTIVE',
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  color: AppColors.success,
                  fontWeight: FontWeight.w600,
                  fontSize: 10,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // When background permissions are missing
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        border: Border.all(
          color: AppColors.warning.withValues(alpha: 0.4),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x22000000) : const Color(0x06182230),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: isDark ? 0.20 : 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.battery_alert_rounded,
                  color: AppColors.warning,
                  size: 20,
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
                            'Enable Background Protection',
                            style: TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 14.5,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(Spacing.radiusSm),
                          ),
                          child: Text(
                            '${status.missingPermissionsCount} NEEDED',
                            style: const TextStyle(
                              fontFamily: AppTypography.fontFamily,
                              color: AppColors.warning,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'To guarantee schedules trigger while phone is locked, configure:',
                      style: TextStyle(
                        fontFamily: AppTypography.fontFamily,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (!status.hasDndAccess)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.warning.withValues(alpha: 0.12),
                    foregroundColor: AppColors.warning,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusSm)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  ),
                  onPressed: () => repository.requestDndAccess(),
                  icon: const Icon(Icons.do_not_disturb_on_rounded, size: 15),
                  label: const Text('1. DND Access', style: TextStyle(fontFamily: AppTypography.fontFamily, fontSize: 11.5, fontWeight: FontWeight.w600)),
                ),
              if (!status.isBatteryOptimizationIgnored)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.warning.withValues(alpha: 0.12),
                    foregroundColor: AppColors.warning,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusSm)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  ),
                  onPressed: () => repository.requestIgnoreBatteryOptimizations(),
                  icon: const Icon(Icons.battery_charging_full_rounded, size: 15),
                  label: const Text('2. Unrestrict Battery', style: TextStyle(fontFamily: AppTypography.fontFamily, fontSize: 11.5, fontWeight: FontWeight.w600)),
                ),
              if (!status.canScheduleExactAlarms)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.warning.withValues(alpha: 0.12),
                    foregroundColor: AppColors.warning,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusSm)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  ),
                  onPressed: () => repository.requestExactAlarmPermission(),
                  icon: const Icon(Icons.alarm_rounded, size: 15),
                  label: const Text('3. Exact Alarms', style: TextStyle(fontFamily: AppTypography.fontFamily, fontSize: 11.5, fontWeight: FontWeight.w600)),
                ),
              if (!status.hasNotificationPermission)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.warning.withValues(alpha: 0.12),
                    foregroundColor: AppColors.warning,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusSm)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  ),
                  onPressed: () => repository.requestNotificationPermission(),
                  icon: const Icon(Icons.notifications_active_rounded, size: 15),
                  label: const Text('4. Notifications', style: TextStyle(fontFamily: AppTypography.fontFamily, fontSize: 11.5, fontWeight: FontWeight.w600)),
                ),
              if (!status.hasLocationPermission)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: 0.12),
                    foregroundColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusSm)),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  ),
                  onPressed: () => repository.requestLocationPermission(),
                  icon: const Icon(Icons.location_on_rounded, size: 15),
                  label: const Text('5. Location Access', style: TextStyle(fontFamily: AppTypography.fontFamily, fontSize: 11.5, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
