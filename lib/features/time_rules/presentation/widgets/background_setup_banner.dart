import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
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
        margin: const EdgeInsets.only(bottom: 20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : const Color(0xFFF0FDF4),
          borderRadius: BorderRadius.circular(Spacing.radiusLg),
          border: Border.all(
            color: isDark ? AppColors.success.withValues(alpha: 0.35) : const Color(0xFFBBF7D0),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: isDark ? const Color(0x22000000) : const Color(0x0A0B1020),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: isDark ? 0.20 : 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.shield_rounded, color: AppColors.success, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Background Protection Active',
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextPrimary : const Color(0xFF14532D),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.1,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'Routines trigger reliably even when screen is locked.',
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextSecondary : const Color(0xFF166534),
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: isDark ? 0.20 : 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'ACTIVE',
                style: TextStyle(
                  color: AppColors.success,
                  fontWeight: FontWeight.w800,
                  fontSize: 10,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // When background permissions are missing
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1F1710) : const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(Spacing.radiusLg),
        border: Border.all(
          color: isDark ? const Color(0xFF78350F) : const Color(0xFFFED7AA),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x33000000) : const Color(0x0A0B1020),
            blurRadius: 14,
            offset: const Offset(0, 4),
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
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: isDark ? 0.22 : 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.battery_alert_rounded,
                  color: AppColors.warning,
                  size: 22,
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
                              color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.warning,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${status.missingPermissionsCount} NEEDED',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'To guarantee silence routines trigger on mobile even when your screen is locked or SilenceSync is closed, configure:',
                      style: TextStyle(
                        color: isDark ? const Color(0xFFD1D5DB) : const Color(0xFF78350F),
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!status.hasDndAccess)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark ? const Color(0xFF2E2419) : const Color(0xFFFFEDD5),
                    foregroundColor: isDark ? const Color(0xFFFDE68A) : const Color(0xFF9A3412),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusSm)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onPressed: () => repository.requestDndAccess(),
                  icon: const Icon(Icons.do_not_disturb_on_rounded, size: 16),
                  label: const Text('1. DND Access', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              if (!status.isBatteryOptimizationIgnored)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark ? const Color(0xFF2E2419) : const Color(0xFFFFEDD5),
                    foregroundColor: isDark ? const Color(0xFFFDE68A) : const Color(0xFF9A3412),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusSm)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onPressed: () => repository.requestIgnoreBatteryOptimizations(),
                  icon: const Icon(Icons.battery_charging_full_rounded, size: 16),
                  label: const Text('2. Unrestrict Battery', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              if (!status.canScheduleExactAlarms)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark ? const Color(0xFF2E2419) : const Color(0xFFFFEDD5),
                    foregroundColor: isDark ? const Color(0xFFFDE68A) : const Color(0xFF9A3412),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusSm)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onPressed: () => repository.requestExactAlarmPermission(),
                  icon: const Icon(Icons.alarm_rounded, size: 16),
                  label: const Text('3. Exact Alarms', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              if (!status.hasNotificationPermission)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark ? const Color(0xFF2E2419) : const Color(0xFFFFEDD5),
                    foregroundColor: isDark ? const Color(0xFFFDE68A) : const Color(0xFF9A3412),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusSm)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onPressed: () => repository.requestNotificationPermission(),
                  icon: const Icon(Icons.notifications_active_rounded, size: 16),
                  label: const Text('4. Notifications', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              if (!status.hasLocationPermission)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark ? const Color(0xFF1E2842) : const Color(0xFFEEF2FF),
                    foregroundColor: AppColors.primaryLight,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Spacing.radiusSm)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onPressed: () => repository.requestLocationPermission(),
                  icon: const Icon(Icons.location_on_rounded, size: 16),
                  label: const Text('5. Location Access', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
