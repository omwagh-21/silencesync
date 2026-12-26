import 'package:flutter/material.dart';
import '../../custom_config.dart';
import '../theme/app_colors.dart';
import 'sound_scheduler_service.dart';

/// PermissionGuard provides proactive checks and user-friendly dialogs
/// when enabling time schedules, geofences, and calendar meeting automations.
class PermissionGuard {
  static final SoundSchedulerService _soundService = SoundSchedulerService();

  /// Verifies Do Not Disturb access when turning on a silent routine.
  /// If not granted, prompts the user with an explanation and an action to grant it.
  /// Returns `true` if permission is granted or user proceeded to grant it.
  static Future<bool> checkAndPromptDnd(
    BuildContext context, {
    String routineTitle = 'this routine',
  }) async {
    final hasDnd = await _soundService.isDndAccessGranted();
    if (hasDnd) return true;

    if (!context.mounted) return false;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final proceed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        icon: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.do_not_disturb_on_rounded,
            color: Color(0xFFF59E0B),
            size: 28,
          ),
        ),
        title: Text(
          'Do Not Disturb Access Required',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Android strictly requires "Do Not Disturb" (Notification Policy) access to automatically mute calls, alarms, and notifications for "$routineTitle".',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkInputFill : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tap "Grant Access" and allow ${CustomConfig.appName} in Android Settings.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Not Now',
              style: TextStyle(
                color: isDark ? AppColors.darkTextSecondary : AppColors.textMuted,
              ),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Grant Access', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (proceed == true) {
      await _soundService.requestDndAccess();
      return true;
    }
    return false;
  }

  /// Verifies Location permission and Device GPS state when turning on a Geofence.
  /// If not granted, prompts the user. Returns `true` if permissions are satisfied.
  static Future<bool> checkAndPromptLocation(
    BuildContext context, {
    String zoneName = 'this location',
  }) async {
    final hasLoc = await _soundService.isLocationPermissionGranted();
    final isGpsOn = await _soundService.isLocationServiceEnabled();

    if (hasLoc && isGpsOn) return true;

    if (!context.mounted) return false;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    // 1. If Location Permission is missing
    if (!hasLoc) {
      final proceed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: isDark ? AppColors.darkCard : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          icon: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.accentGreen.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.location_on_rounded,
              color: AppColors.accentGreen,
              size: 28,
            ),
          ),
          title: Text(
            'Location Permission Required',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
          content: Text(
            'To automatically detect when you enter or leave "$zoneName" and adjust sound profiles accordingly, QuiteTime requires Location permission.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Not Now'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accentGreen,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Allow Location', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );

      if (proceed == true) {
        await _soundService.requestLocationPermission();
      } else {
        return false;
      }
    }

    if (!context.mounted) return false;

    // 2. If Device GPS is turned off
    final gpsNow = await _soundService.isLocationServiceEnabled();
    if (!gpsNow && context.mounted) {
      final turnOn = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: isDark ? AppColors.darkCard : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Turn On Device Location (GPS)'),
          content: Text(
            'Your device Location service is disabled. Geofence quiet zones for "$zoneName" cannot be triggered while GPS is off.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Skip'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Open Settings'),
            ),
          ],
        ),
      );

      if (turnOn == true) {
        await _soundService.openLocationSettings();
      }
    }

    return true;
  }

  /// Verifies Calendar permission when enabling meeting automations or calendar sync.
  static Future<bool> checkAndPromptCalendar(BuildContext context) async {
    final hasCal = await _soundService.isCalendarPermissionGranted();
    if (hasCal) return true;

    if (!context.mounted) return false;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final proceed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        icon: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.calendar_month_rounded,
            color: AppColors.primary,
            size: 28,
          ),
        ),
        title: Text(
          'Calendar Permission Required',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
          ),
        ),
        content: Text(
          'To automatically silence your phone during calendar meetings, exams, and classes, ${CustomConfig.appName} requires permission to read your device calendar.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Not Now'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Allow Calendar', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (proceed == true) {
      await _soundService.requestCalendarPermission();
      return true;
    }
    return false;
  }

  /// Verifies Contacts permission when importing or choosing VIP emergency contacts.
  static Future<bool> checkAndPromptContacts(BuildContext context) async {
    final hasContacts = await _soundService.isContactsPermissionGranted();
    if (hasContacts) return true;

    if (!context.mounted) return false;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    const red = Color(0xFFE11D48);

    final proceed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        icon: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: red.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.contacts_rounded,
            color: red,
            size: 28,
          ),
        ),
        title: Text(
          'Contacts Access Required',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${CustomConfig.appName} needs permission to read your contacts so you can select VIP contacts (family, doctors) whose calls can ring through silent mode.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkInputFill : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.privacy_tip_outlined, size: 16, color: red),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Your contacts stay strictly on your phone and are never uploaded.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Not Now',
              style: TextStyle(
                color: isDark ? AppColors.darkTextSecondary : AppColors.textMuted,
              ),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: red,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Allow Contacts', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (proceed == true) {
      final granted = await _soundService.requestContactsPermission();
      return granted;
    }
    return false;
  }

  /// Verifies Phone State / Call Log permission when enabling repeated call emergency bypass.
  static Future<bool> checkAndPromptPhoneState(BuildContext context) async {
    final hasPhoneState = await _soundService.isPhoneStatePermissionGranted();
    if (hasPhoneState) return true;

    if (!context.mounted) return false;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    const red = Color(0xFFE11D48);

    final proceed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        icon: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: red.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.phone_in_talk_rounded,
            color: red,
            size: 28,
          ),
        ),
        title: Text(
          'Phone Calls Access Required',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'To detect when someone calls multiple times in an emergency and alert you through silent mode, QuiteTime requires Phone Calls permission.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkInputFill : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.shield_outlined, size: 16, color: red),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Used solely to detect repeated incoming calls from the same caller.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Not Now',
              style: TextStyle(
                color: isDark ? AppColors.darkTextSecondary : AppColors.textMuted,
              ),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: red,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Allow Access', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (proceed == true) {
      final granted = await _soundService.requestPhoneStatePermission();
      return granted;
    }
    return false;
  }
}

