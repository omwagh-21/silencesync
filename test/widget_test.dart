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

    expect(find.text('Sign In'), findsWidgets);
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('logs in with Google and opens 4-tab QuiteTime home page', (tester) async {
    await tester.pumpWidget(const SilenceSyncApp());
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    final googleBtn = find.text('Continue with Google');
    expect(googleBtn, findsOneWidget);

    await tester.tap(googleBtn);
    await tester.pumpAndSettle();
    expect(
      find.text('Please accept the User Agreement and Privacy Policy to continue with Google.'),
      findsOneWidget,
    );

    final checkbox = find.byKey(const Key('agreement_policy_checkbox'));
    expect(checkbox, findsOneWidget);
    await tester.tap(checkbox);
    await tester.pumpAndSettle();

    await tester.tap(googleBtn);
    await tester.pumpAndSettle();

    // Verify exact 4-tab bottom navigation
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Routines'), findsWidgets);
    expect(find.text('Places'), findsWidgets);
    expect(find.text('Protection'), findsWidgets);
    expect(find.text('Assistant'), findsNothing);
    expect(find.text('Test Lab'), findsNothing);
  });
}
