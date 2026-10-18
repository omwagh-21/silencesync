import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/data/auth_repository.dart';
import '../../auth/presentation/login_screen.dart';
import '../../home/presentation/home_page.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..forward();

  late final AnimationController _waveController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2500),
  )..repeat();

  late final Animation<double> _fade = CurvedAnimation(
    parent: _entrance,
    curve: Curves.easeOutCubic,
  );

  late final Animation<double> _scale = Tween<double>(begin: 0.88, end: 1.0)
      .animate(CurvedAnimation(parent: _entrance, curve: Curves.easeOutBack));

  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();
    final authRepo = AuthRepository();
    // Non-blocking initialization
    Future.microtask(() => authRepo.initialize());

    _navigationTimer = Timer(const Duration(milliseconds: 2600), () {
      if (!mounted) return;
      final targetPage = authRepo.isAuthenticated ? const HomePage() : const LoginScreen();
      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => targetPage,
          transitionDuration: const Duration(milliseconds: 400),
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
    _waveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.darkBackground,
      body: Stack(
        children: [
          // Ambient Indigo & Violet Glow
          Positioned(
            top: -120,
            right: -100,
            child: _Glow(color: AppColors.primary.withValues(alpha: 0.25), size: 380),
          ),
          Positioned(
            bottom: -140,
            left: -120,
            child: _Glow(color: AppColors.secondary.withValues(alpha: 0.20), size: 400),
          ),
          Positioned(
            top: 250,
            left: -60,
            child: _Glow(color: AppColors.accentGreen.withValues(alpha: 0.08), size: 260),
          ),

          // Fluid animated realistic sine wave background that waves across the screen (GPU isolated)
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _waveController,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _RealisticWaveBackgroundPainter(
                      phase: _waveController.value * 2 * math.pi,
                    ),
                  );
                },
              ),
            ),
          ),

          Center(
            child: FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _scale,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Concentric Animated Acoustic Wave Ripples & Floating Logo (Isolated in RepaintBoundary)
                    RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: _waveController,
                        builder: (context, _) {
                          final waveVal = _waveController.value;
                          final floatOffset = math.sin(waveVal * 2 * math.pi) * 4.5;
                          final pulseScale = 1.0 + 0.02 * math.sin(waveVal * 2 * math.pi);

                          return SizedBox(
                            width: 230,
                            height: 230,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Expanding Sound Wave Ripple Ring 1 (Farthest)
                                _WaveRippleRing(
                                  progress: (waveVal + 0.0) % 1.0,
                                  maxDiameter: 230,
                                  color: AppColors.primary,
                                ),
                                // Expanding Sound Wave Ripple Ring 2 (Middle)
                                _WaveRippleRing(
                                  progress: (waveVal + 0.33) % 1.0,
                                  maxDiameter: 200,
                                  color: AppColors.secondary,
                                ),
                                // Expanding Sound Wave Ripple Ring 3 (Inner)
                                _WaveRippleRing(
                                  progress: (waveVal + 0.66) % 1.0,
                                  maxDiameter: 170,
                                  color: AppColors.primaryLight,
                                ),

                                // Central Floating Logo Container
                                Transform.translate(
                                  offset: Offset(0, floatOffset),
                                  child: Transform.scale(
                                    scale: pulseScale,
                                    child: Container(
                                      width: 135,
                                      height: 135,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: const LinearGradient(
                                          colors: [Color(0xFF1E243D), Color(0xFF131726)],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        border: Border.all(
                                          color: AppColors.primaryLight.withValues(alpha: 0.6),
                                          width: 2.2,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppColors.primary.withValues(alpha: 0.35),
                                            blurRadius: 28,
                                            spreadRadius: 2,
                                          ),
                                        ],
                                      ),
                                      padding: const EdgeInsets.all(12),
                                      child: Image.asset(
                                        'assets/images/silencesync_logo.png',
                                        fit: BoxFit.contain,
                                        errorBuilder: (context, error, stackTrace) => const Icon(
                                          Icons.volume_off_rounded,
                                          size: 58,
                                          color: AppColors.primaryLight,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),

                                // Orbiting Status Dots
                                Positioned(
                                  top: 22 + floatOffset * 0.5,
                                  right: 32,
                                  child: const _StatusDot(color: AppColors.accentGreen),
                                ),
                                Positioned(
                                  bottom: 30 - floatOffset * 0.5,
                                  left: 28,
                                  child: const _StatusDot(color: AppColors.secondary),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 28),

                    // App Title
                    const Text(
                      'SilentSync',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Tagline
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.darkCard,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.darkBorder),
                      ),
                      child: const Text(
                        'Silence That Understands Your Schedule.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.darkTextSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),

                    // Ultra-smooth GPU accelerated Audio Wave Bars
                    RepaintBoundary(
                      child: _AnimatedSoundWaveBars(waveAnimation: _waveController),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Bottom Footer Info
          const Positioned(
            left: 0,
            right: 0,
            bottom: 26,
            child: Text(
              'Smart Phone Silencer · Engineering Project',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF6B7280),
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WaveRippleRing extends StatelessWidget {
  final double progress;
  final double maxDiameter;
  final Color color;

  const _WaveRippleRing({
    required this.progress,
    required this.maxDiameter,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final diameter = 135.0 + (maxDiameter - 135.0) * progress;
    final opacity = (1.0 - progress).clamp(0.0, 1.0) * 0.40;

    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withValues(alpha: opacity),
          width: 1.5 + (1.0 - progress) * 1.5,
        ),
      ),
    );
  }
}

class _RealisticWaveBackgroundPainter extends CustomPainter {
  final double phase;

  static final Paint _paint1 = Paint()
    ..color = AppColors.secondary.withValues(alpha: 0.12)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 2.8;

  static final Paint _paint2 = Paint()
    ..color = AppColors.primary.withValues(alpha: 0.16)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 3.2;

  static final Paint _paint3 = Paint()
    ..color = AppColors.accentGreen.withValues(alpha: 0.09)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 2.0;

  _RealisticWaveBackgroundPainter({required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height * 0.46;
    const double step = 14.0;

    // Wave 1 - Ambient Violet Wave
    final path1 = Path();
    path1.moveTo(0, midY);
    for (double x = 0; x <= size.width + step; x += step) {
      final y = midY +
          math.sin((x / size.width * 2 * math.pi * 1.2) + phase) * 26 +
          math.cos((x / size.width * 2 * math.pi * 0.8) + phase * 0.5) * 12;
      path1.lineTo(x, y);
    }
    canvas.drawPath(path1, _paint1);

    // Wave 2 - Primary Indigo Wave
    final path2 = Path();
    path2.moveTo(0, midY);
    for (double x = 0; x <= size.width + step; x += step) {
      final y = midY +
          math.sin((x / size.width * 2 * math.pi * 1.5) + phase * 1.3) * 32 +
          math.sin((x / size.width * 2 * math.pi * 0.5) - phase) * 8;
      path2.lineTo(x, y);
    }
    canvas.drawPath(path2, _paint2);

    // Wave 3 - Accent Cyan/Green Wave
    final path3 = Path();
    path3.moveTo(0, midY);
    for (double x = 0; x <= size.width + step; x += step) {
      final y = midY +
          math.sin((x / size.width * 2 * math.pi * 2.0) + phase * 1.6) * 16;
      path3.lineTo(x, y);
    }
    canvas.drawPath(path3, _paint3);
  }

  @override
  bool shouldRepaint(covariant _RealisticWaveBackgroundPainter oldDelegate) {
    return oldDelegate.phase != phase;
  }
}

class _AnimatedSoundWaveBars extends StatelessWidget {
  final Animation<double> waveAnimation;

  const _AnimatedSoundWaveBars({required this.waveAnimation});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: waveAnimation,
      builder: (context, _) {
        return CustomPaint(
          size: const Size(120, 36),
          painter: _SoundWaveBarsPainter(phase: waveAnimation.value * 2 * math.pi),
        );
      },
    );
  }
}

class _SoundWaveBarsPainter extends CustomPainter {
  final double phase;

  static final Paint _paintPrimary = Paint()..color = AppColors.primary;
  static final Paint _paintSecondary = Paint()..color = AppColors.secondary;
  static final Paint _paintAccent = Paint()..color = AppColors.accentGreen;

  _SoundWaveBarsPainter({required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    const int barCount = 11;
    final double barWidth = 3.5;
    final double spacing = (size.width - (barCount * barWidth)) / (barCount - 1);

    for (int i = 0; i < barCount; i++) {
      final distFromCenter = (i - (barCount / 2)).abs() / (barCount / 2);
      final envelope = 1.0 - (distFromCenter * 0.45);
      final rawSin = (math.sin(phase * 1.4 + i * 0.6) + 1.0) / 2.0;
      final height = (8.0 + rawSin * 24.0) * envelope;

      final x = i * (barWidth + spacing);
      final y = (size.height - height) / 2;

      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, barWidth, height),
        const Radius.circular(3),
      );

      final paint = i % 3 == 0
          ? _paintPrimary
          : (i % 3 == 1 ? _paintSecondary : _paintAccent);
      canvas.drawRRect(rrect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SoundWaveBarsPainter oldDelegate) {
    return oldDelegate.phase != phase;
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.8),
            blurRadius: 8,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}
