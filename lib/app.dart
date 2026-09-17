import 'package:flutter/material.dart';

import 'app/router/app_router.dart';
import 'app/router/route_names.dart';
import 'core/theme/app_theme.dart';

class SilenceSyncApp extends StatelessWidget {
  const SilenceSyncApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SilenceSync',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: RouteNames.splash,
      onGenerateRoute: AppRouter.generateRoute,
    );
  }
}
