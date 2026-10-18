import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silencesync/app/app.dart';

import 'package:silencesync/features/auth/data/auth_repository.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthRepository().resetForTesting();
  });

  testWidgets('shows splash screen and transitions to LoginScreen when unauthenticated', (tester) async {
    await tester.pumpWidget(const SilenceSyncApp());
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(Image), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    // Verify LoginScreen is displayed
    expect(find.text('Sign In'), findsWidgets);
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('logs in with Google and opens home page', (tester) async {
    await tester.pumpWidget(const SilenceSyncApp());
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    // Tap Continue with Google
    final googleBtn = find.text('Continue with Google');
    expect(googleBtn, findsOneWidget);
    await tester.tap(googleBtn);
    await tester.pumpAndSettle();

    // Verify HomePage is displayed
    expect(find.text('Stay in control of your sound'), findsOneWidget);
    expect(find.text('Sound profile'), findsOneWidget);
    expect(find.text('Schedules'), findsWidgets);
  });
}
