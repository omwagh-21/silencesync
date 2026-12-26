import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/spacing.dart';
import '../../../../custom_config.dart';

/// Modal dialog displaying QuiteTime's User Agreement & Privacy Policy.
class UserAgreementDialog extends StatelessWidget {
  final VoidCallback? onAccept;

  const UserAgreementDialog({super.key, this.onAccept});

  static Future<bool?> show(BuildContext context, {VoidCallback? onAccept}) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => UserAgreementDialog(
        onAccept: onAccept,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final dividerColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(Spacing.radiusXl),
          border: Border.all(color: borderColor, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.40 : 0.12),
              blurRadius: 28,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 16, 16),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: primaryAccent.withValues(alpha: isDark ? 0.20 : 0.10),
                      borderRadius: BorderRadius.circular(Spacing.radiusMd),
                    ),
                    child: Icon(Icons.verified_user_rounded, color: primaryAccent, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'User Agreement & Policy',
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            color: textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${CustomConfig.appName} – ${CustomConfig.appTagline}',
                          style: TextStyle(
                            fontFamily: AppTypography.fontFamily,
                            color: textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, color: textSecondary, size: 20),
                    splashRadius: 20,
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: dividerColor),

            // Scrollable Policy Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSection(
                      context: context,
                      title: '1. Acceptance of Terms',
                      content:
                          'By using ${CustomConfig.appName} ("the Application"), including Sign In, Account Creation, or Guest Demo Mode, you acknowledge that you have read, understood, and agreed to be bound by this User Agreement and Privacy Policy.',
                      isDark: isDark,
                      primaryAccent: primaryAccent,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                    const SizedBox(height: 16),
                    _buildSection(
                      context: context,
                      title: '2. Sound Silencing & Automation',
                      content:
                          '${CustomConfig.appName} controls your device audio profiles (Silent, Vibrate, and Normal) according to your scheduled time routines, calendar meetings, geofence locations, and manual overrides. The app operates locally on your device to execute sound transitions.',
                      isDark: isDark,
                      primaryAccent: primaryAccent,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                    const SizedBox(height: 16),
                    _buildSection(
                      context: context,
                      title: '3. Device Permissions & Privacy',
                      content:
                          '${CustomConfig.appName} requires specific system permissions solely to deliver smart silencing:\n'
                          '• Do Not Disturb (DND) Access: To switch ringer modes seamlessly.\n'
                          '• Phone State & Contacts: To identify incoming calls for VIP bypass and Muted Contacts filtering.\n'
                          '• SMS Receiver: To mute alert chimes for user-designated muted numbers.\n'
                          '• Location (Optional): To enable location-based silent geofences.\n\n'
                          'We do NOT sell, lease, or distribute your private contacts, call logs, SMS contents, or location history.',
                      isDark: isDark,
                      primaryAccent: primaryAccent,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                    const SizedBox(height: 16),
                    _buildSection(
                      context: context,
                      title: '4. Emergency Overrides & Safeguards',
                      content:
                          '${CustomConfig.appName} includes safeguards such as Repeated Call Detection and VIP Contact Whitelisting to allow critical incoming calls through during quiet hours. While ${CustomConfig.appName} strives for maximum reliability, users acknowledge that cellular network limitations, third-party OS battery killers, and OEM background restrictions may occasionally affect ringer adjustments.',
                      isDark: isDark,
                      primaryAccent: primaryAccent,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                    const SizedBox(height: 16),
                    _buildSection(
                      context: context,
                      title: '5. Account & Guest Access',
                      content:
                          '• Registered Accounts: Account info is securely authenticated via Firebase Auth.\n'
                          '• Guest Mode: Allows exploring local routines and meetings without cloud synchronization. Guest data is retained on the local device only.',
                      isDark: isDark,
                      primaryAccent: primaryAccent,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                    const SizedBox(height: 16),
                    _buildSection(
                      context: context,
                      title: '6. Updates & Inquiries',
                      content:
                          'We may update these terms periodically to reflect new features or platform requirements. Continued use after changes indicates acceptance.',
                      isDark: isDark,
                      primaryAccent: primaryAccent,
                      textPrimary: textPrimary,
                      textSecondary: textSecondary,
                    ),
                  ],
                ),
              ),
            ),

            Divider(height: 1, color: dividerColor),

            // Footer Actions
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: textSecondary,
                        side: BorderSide(color: borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Spacing.radiusButton),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      onPressed: () => Navigator.of(context).pop(false),
                      child: Text(
                        'Decline',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: primaryAccent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Spacing.radiusButton),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        elevation: 0,
                      ),
                      onPressed: () {
                        Navigator.of(context).pop(true);
                        onAccept?.call();
                      },
                      icon: const Icon(Icons.check_rounded, size: 17),
                      label: Text(
                        'Accept & Agree',
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection({
    required BuildContext context,
    required String title,
    required String content,
    required bool isDark,
    required Color primaryAccent,
    required Color textPrimary,
    required Color textSecondary,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            color: textPrimary,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          content,
          style: TextStyle(
            fontFamily: AppTypography.fontFamily,
            color: textSecondary,
            fontSize: 12.5,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}
