import 'package:flutter/material.dart';

import 'app/app.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/data/auth_repository.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeController().initialize();
  await AuthRepository().initialize();
  runApp(const SilenceSyncApp());
}
