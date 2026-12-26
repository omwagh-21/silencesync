import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/spacing.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/data/auth_repository.dart';

/// Shows a dialog or modal bottom sheet prompting guest users to log in or register
/// when they attempt to access modules restricted from guest mode.
///
/// Returns `true` if the user completed login, `false` otherwise.
Future<bool> showGuestLoginPrompt(
  BuildContext context, {
  required String moduleName,
  String? description,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;

  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            borderRadius: BorderRadius.circular(Spacing.radiusXl),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon Badge
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: primaryAccent.withValues(alpha: isDark ? 0.18 : 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.lock_person_rounded,
                  color: primaryAccent,
                  size: 26,
                ),
              ),
              const SizedBox(height: 16),

              // Title
              Text(
                'Sign In Required',
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),

              // Subtitle / Prompt
              Text(
                'Guest access includes Home, Schedules, and Meetings. Please sign in or register to unlock $moduleName.',
                style: TextStyle(
                  fontFamily: AppTypography.fontFamily,
                  color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                  fontSize: 13.5,
                  height: 1.45,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),

              // Permissions & Scope Badge Container
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBackground : AppColors.lightSecondaryBg,
                  borderRadius: BorderRadius.circular(Spacing.radiusMd),
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
                child: Column(
                  children: [
                    const _FeatureScopeRow(
                      icon: Icons.check_circle_rounded,
                      color: AppColors.success,
                      label: 'Schedules & Quiet Routines',
                      status: 'Guest Active',
                    ),
                    const SizedBox(height: 8),
                    const _FeatureScopeRow(
                      icon: Icons.check_circle_rounded,
                      color: AppColors.success,
                      label: 'Calendar Meetings Sync',
                      status: 'Guest Active',
                    ),
                    const SizedBox(height: 8),
                    _FeatureScopeRow(
                      icon: Icons.lock_rounded,
                      color: AppColors.error,
                      label: moduleName,
                      status: 'Sign In Required',
                      isLocked: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                        side: BorderSide(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Spacing.radiusMd),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text(
                        'Not Now',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontWeight: FontWeight.w500,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: primaryAccent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Spacing.radiusMd),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        elevation: 0,
                      ),
                      onPressed: () => Navigator.pop(ctx, true),
                      icon: const Icon(Icons.login_rounded, size: 16),
                      label: const Text(
                        'Sign In',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );

  if (result == true && context.mounted) {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const LoginScreen(),
      ),
    );
    return !AuthRepository().isGuest;
  }

  return false;
}

class _FeatureScopeRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String status;
  final bool isLocked;

  const _FeatureScopeRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.status,
    this.isLocked = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 12,
              fontWeight: isLocked ? FontWeight.w600 : FontWeight.w400,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(Spacing.radiusSm),
          ),
          child: Text(
            status,
            style: TextStyle(
              fontFamily: AppTypography.fontFamily,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}
