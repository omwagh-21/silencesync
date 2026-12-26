import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../custom_config.dart';
import '../features/splash/presentation/splash_screen.dart';

class SilenceSyncApp extends StatelessWidget {
  const SilenceSyncApp({super.key});

  @override
  Widget build(BuildContext context) {
    final supportedLocales = CustomConfig.defaultLocale == const Locale('en', 'US')
        ? const <Locale>[Locale('en', 'US')]
        : <Locale>[CustomConfig.defaultLocale, const Locale('en', 'US')];

    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: CustomConfig.appName,
          locale: CustomConfig.defaultLocale,
          supportedLocales: supportedLocales,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeController.instance.themeMode,
          builder: (context, child) {
            final mediaQuery = MediaQuery.of(context);
            return MediaQuery(
              data: mediaQuery.copyWith(
                alwaysUse24HourFormat: CustomConfig.use24HourFormat,
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: const SplashScreen(),
        );
      },
    );
  }
}
