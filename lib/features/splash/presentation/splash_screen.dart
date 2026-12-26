import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/theme/spacing.dart';
import '../../../custom_config.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/login_screen.dart';
import '../../home/presentation/home_page.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
  )..forward();

  late final Animation<double> _fade = CurvedAnimation(
    parent: _entrance,
    curve: Curves.easeOutCubic,
  );

  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();
    final authRepo = AuthRepository();
    Future.microtask(() => authRepo.initialize());

    _navigationTimer = Timer(const Duration(milliseconds: 2200), () {
      if (!mounted) return;
      final targetPage = authRepo.isAuthenticated ? const HomePage() : const LoginScreen();
      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => targetPage,
          transitionDuration: const Duration(milliseconds: 260),
          transitionsBuilder: (_, animation, _, child) => FadeTransition(
            opacity: animation,
            child: child,
          ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryAccent = isDark ? AppColors.darkPrimary : AppColors.primary;
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: FadeTransition(
                opacity: _fade,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Clean bordered rounded-square app icon container
                      Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(Spacing.radiusXl),
                          border: Border.all(
                            color: borderColor,
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: isDark
                                  ? Colors.black.withValues(alpha: 0.28)
                                  : const Color(0x0D0F172A),
                              blurRadius: 20,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(Spacing.md),
                        child: Image.asset(
                          'assets/images/silencesync_heritage_refresh.png',
                          cacheWidth: (96 * MediaQuery.devicePixelRatioOf(context)).round().clamp(64, 512),
                          cacheHeight: (96 * MediaQuery.devicePixelRatioOf(context)).round().clamp(64, 512),
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                          errorBuilder: (context, error, stackTrace) => Icon(
                            Icons.volume_off_rounded,
                            size: 44,
                            color: primaryAccent,
                          ),
                        ),
                      ),
                      const SizedBox(height: Spacing.xl),

                      // Brand Name
                      Text(
                        CustomConfig.appName,
                        style: TextStyle(
                          fontFamily: AppTypography.fontFamily,
                          color: textPrimary,
                          fontSize: CustomConfig.displayFontSize,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: Spacing.xs + 2),

                      // Feature descriptor
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSecondaryBg : AppColors.lightSecondaryBg,
                          borderRadius: BorderRadius.circular(Spacing.radiusSm),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.shield_outlined, size: 14, color: primaryAccent),
                            const SizedBox(width: 6),
                            Text(
                              CustomConfig.appTagline,
                              style: TextStyle(
                                fontFamily: AppTypography.fontFamily,
                                color: textSecondary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: Spacing.xxxl),

                      // Subtle linear loading bar
                      SizedBox(
                        width: 120,
                        child: LinearProgressIndicator(
                          minHeight: 3,
                          borderRadius: const BorderRadius.all(Radius.circular(2)),
                          backgroundColor: borderColor,
                          valueColor: AlwaysStoppedAnimation<Color>(primaryAccent),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            if (CustomConfig.showAppFooter)
              Positioned(
                left: 24,
                right: 24,
                bottom: 24,
                child: Text(
                  CustomConfig.splashFooterText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppTypography.fontFamily,
                    color: isDark ? AppColors.darkTextMuted : AppColors.mutedText,
                    fontSize: CustomConfig.smallLabelFontSize,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
