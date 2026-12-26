import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/spacing.dart';
import '../login_screen.dart';

/// Modal dialog shown when an account is deleted or disabled in Firebase.
class AccountSuspendedDialog extends StatelessWidget {
  final String? email;
  final String? reason;
  final VoidCallback? onDismiss;

  const AccountSuspendedDialog({
    super.key,
    this.email,
    this.reason,
    this.onDismiss,
  });

  static Future<void> show(
    BuildContext context, {
    String? email,
    String? reason,
    VoidCallback? onDismiss,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AccountSuspendedDialog(
          email: email,
          reason: reason,
          onDismiss: onDismiss,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 400),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(Spacing.radiusXl),
          border: Border.all(
            color: AppColors.error.withValues(alpha: isDark ? 0.45 : 0.30),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.error.withValues(alpha: isDark ? 0.25 : 0.12),
              blurRadius: 28,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Suspended / Blocked Icon Badge
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: isDark ? 0.20 : 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.5),
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.block_rounded,
                color: AppColors.error,
                size: 30,
              ),
            ),
            const SizedBox(height: Spacing.md),

            // Title
            Text(
              'Account Suspended',
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                color: textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Spacing.xs + 2),

            // Main Message
            Text(
              'Your account has been suspended.',
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                color: AppColors.error,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Spacing.sm),

            // Explanatory detail
            Text(
              email != null && email!.isNotEmpty
                  ? 'The account associated with $email has been deleted or disabled in Firebase. Access to QuiteTime has been revoked.'
                  : 'This account or email was removed from Firebase by the administrator. Access to QuiteTime has been revoked.',
              style: TextStyle(
                fontFamily: AppTypography.fontFamily,
                color: textSecondary,
                fontSize: 13,
                height: 1.45,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Spacing.xl),

            // Action Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(Spacing.radiusMd),
                  ),
                  elevation: 0,
                ),
                onPressed: () {
                  Navigator.of(context).pop();
                  if (onDismiss != null) {
                    onDismiss!();
                  } else {
                    Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute<void>(
                        builder: (_) => const LoginScreen(),
                      ),
                      (route) => false,
                    );
                  }
                },
                child: Text(
                  'Back to Sign In',
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

