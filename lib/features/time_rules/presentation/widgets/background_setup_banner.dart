import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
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
          color: isDark ? AppColors.darkCard : const Color(0xFFEDFBF4),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark ? AppColors.accentGreen.withValues(alpha: 0.4) : const Color(0xFFB5EAD0),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.accentGreen.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.accentGreen.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.shield_rounded, color: AppColors.accentGreen, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Background Protection Active',
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextPrimary : const Color(0xFF1E5B26),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'Routines trigger reliably even when screen is locked.',
                    style: TextStyle(
                      color: isDark ? AppColors.darkTextSecondary : const Color(0xFF2E7D32),
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.accentGreen.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'ACTIVE',
                style: TextStyle(
                  color: AppColors.accentGreen,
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
        color: isDark ? AppColors.darkCard : const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.warningOrange.withValues(alpha: 0.4) : const Color(0xFFFFDBB5),
          width: 1.3,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10FF9800),
            blurRadius: 12,
            offset: Offset(0, 5),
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
                  color: const Color(0xFFFF9800).withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.battery_alert_rounded,
                  color: Color(0xFFD96B00),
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
                              color: isDark ? AppColors.darkTextPrimary : const Color(0xFF7C3300),
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD96B00),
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
                        color: isDark ? AppColors.darkTextSecondary : const Color(0xFF9E4B0E),
                        fontSize: 12,
                        height: 1.35,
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
                    backgroundColor: const Color(0xFFFFE0B2),
                    foregroundColor: const Color(0xFF8C3B00),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onPressed: () => repository.requestDndAccess(),
                  icon: const Icon(Icons.do_not_disturb_on_rounded, size: 16),
                  label: const Text('1. DND Access', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              if (!status.isBatteryOptimizationIgnored)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFFF0D4),
                    foregroundColor: const Color(0xFF944502),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onPressed: () => repository.requestIgnoreBatteryOptimizations(),
                  icon: const Icon(Icons.battery_charging_full_rounded, size: 16),
                  label: const Text('2. Unrestrict Battery', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              if (!status.canScheduleExactAlarms)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFFECB3),
                    foregroundColor: const Color(0xFF7A4A00),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onPressed: () => repository.requestExactAlarmPermission(),
                  icon: const Icon(Icons.alarm_rounded, size: 16),
                  label: const Text('3. Exact Alarms', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              if (!status.hasNotificationPermission)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFFE0B2),
                    foregroundColor: const Color(0xFF8C3B00),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  onPressed: () => repository.requestNotificationPermission(),
                  icon: const Icon(Icons.notifications_active_rounded, size: 16),
                  label: const Text('4. Notifications', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              if (!status.hasLocationPermission)
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFEEF2FF),
                    foregroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
