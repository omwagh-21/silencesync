import 'dart:async';

import 'package:flutter/material.dart';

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
    duration: const Duration(milliseconds: 1100),
  )..forward();
  late final Animation<double> _fade = CurvedAnimation(
    parent: _entrance,
    curve: Curves.easeOutCubic,
  );
  late final Animation<double> _scale = Tween<double>(begin: 0.82, end: 1)
      .animate(CurvedAnimation(parent: _entrance, curve: Curves.easeOutBack));
  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();
    _navigationTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => const HomePage(),
          transitionDuration: const Duration(milliseconds: 500),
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
    return Scaffold(
      backgroundColor: const Color(0xFF080D1C),
      body: Stack(
        children: [
          const Positioned(
            top: -155,
            right: -130,
            child: _Glow(color: Color(0x553855F5), size: 390),
          ),
          const Positioned(
            bottom: -190,
            left: -150,
            child: _Glow(color: Color(0x3336D8D0), size: 420),
          ),
          Center(
            child: FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _scale,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 242,
                      height: 242,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 242,
                            height: 242,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white10),
                            ),
                          ),
                          Container(
                            width: 202,
                            height: 202,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white12),
                            ),
                          ),
                          Container(
                            width: 164,
                            height: 164,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF121C36),
                              border: Border.all(color: const Color(0xFF28395F)),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x554765E8),
                                  blurRadius: 42,
                                  spreadRadius: 4,
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.all(27),
                            child: Image.asset(
                              'assets/images/silencesync_logo.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                          const Positioned(
                            top: 31,
                            right: 38,
                            child: _StatusDot(color: Color(0xFF55E4C3)),
                          ),
                          const Positioned(
                            bottom: 48,
                            left: 25,
                            child: _StatusDot(color: Color(0xFF6587FF)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 34),
                    const Text(
                      'SilentSync',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'QUIET, ON YOUR TERMS',
                      style: TextStyle(
                        color: Color(0xFFAAB6D3),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 2.8,
                      ),
                    ),
                    const SizedBox(height: 38),
                    const _SoundPulse(),
                  ],
                ),
              ),
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 34,
            child: Text(
              'A little more calm in every day',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF687590), fontSize: 12),
            ),
          ),
        ],
      ),
    );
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
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 12)],
      ),
    );
  }
}

class _SoundPulse extends StatelessWidget {
  const _SoundPulse();

  @override
  Widget build(BuildContext context) {
    const heights = [10.0, 17.0, 25.0, 14.0, 31.0, 18.0, 11.0];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final height in heights)
          Container(
            width: 4,
            height: height,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: const Color(0xFF708BFF).withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
      ],
    );
  }
}
