import 'package:flutter/material.dart';

import '../features/splash/presentation/splash_screen.dart';

class SilenceSyncApp extends StatelessWidget {
  const SilenceSyncApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SilentSync',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4765E8)),
        useMaterial3: true,
      ),
      home: const SplashScreen(),
    );
  }
}
