import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silencesync/features/auth/data/auth_repository.dart';
import 'package:silencesync/features/auth/presentation/login_screen.dart';
import 'package:silencesync/features/auth/presentation/widgets/user_agreement_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthRepository().resetForTesting();
  });

  Widget buildTestLoginScreen() {
    return const MaterialApp(
      home: Scaffold(
        body: LoginScreen(),
      ),
    );
  }

  group('User Agreement & Policy Checkbox Tests', () {
    testWidgets('Agreement checkbox renders on LoginScreen', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestLoginScreen());
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('agreement_policy_checkbox')), findsOneWidget);
      expect(find.text('I agree to the '), findsOneWidget);
      expect(find.text('User Agreement'), findsOneWidget);
      expect(find.text('Privacy Policy'), findsOneWidget);
    });

    testWidgets('Sign In is blocked and displays error if checkbox is unchecked', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestLoginScreen());
      await tester.pumpAndSettle();

      // Enter email and password
      await tester.enterText(find.widgetWithText(TextFormField, 'Email address'), 'user@example.com');
      await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'secret123');

      // Tap Sign In without checking agreement
      final signInBtn = find.widgetWithText(FilledButton, 'Sign In');
      await tester.ensureVisible(signInBtn);
      await tester.tap(signInBtn);
      await tester.pumpAndSettle();

      // Verify blocked with agreement policy error
      expect(find.text('Please accept the User Agreement and Privacy Policy to sign in.'), findsOneWidget);
      expect(find.text('Please check this box to agree before continuing.'), findsOneWidget);
    });

    testWidgets('Guest sign in is blocked if agreement checkbox is unchecked', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestLoginScreen());
      await tester.pumpAndSettle();

      final guestBtn = find.text('Continue as Guest (Demo Mode)');
      expect(guestBtn, findsOneWidget);

      await tester.ensureVisible(guestBtn);
      // Tap Continue as Guest without agreeing
      await tester.tap(guestBtn);
      await tester.pumpAndSettle();

      // Verify blocked with error
      expect(find.text('Please accept the User Agreement and Privacy Policy to continue as Guest.'), findsOneWidget);
      expect(find.text('Please check this box to agree before continuing.'), findsOneWidget);
    });

    testWidgets('Create Account registration is blocked if agreement checkbox is unchecked', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestLoginScreen());
      await tester.pumpAndSettle();

      // Switch to Create Account tab
      final createAccountTab = find.text('Create Account');
      await tester.tap(createAccountTab);
      await tester.pumpAndSettle();

      // Fill in name and email
      await tester.enterText(find.widgetWithText(TextFormField, 'Your full name'), 'Alex Morgan');
      await tester.enterText(find.widgetWithText(TextFormField, 'Email address'), 'alex@example.com');

      // Tap Send Verification Email without checking agreement
      final sendBtn = find.widgetWithText(FilledButton, 'Send Verification Email');
      await tester.ensureVisible(sendBtn);
      await tester.tap(sendBtn);
      await tester.pumpAndSettle();

      // Verify blocked with error
      expect(find.text('Please accept the User Agreement and Privacy Policy to create an account.'), findsOneWidget);
      expect(find.text('Please check this box to agree before continuing.'), findsOneWidget);
    });

    testWidgets('Tapping User Agreement opens dialog, and Accept & Agree checks the box and allows Guest sign in', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildTestLoginScreen());
      await tester.pumpAndSettle();

      // Tap the "User Agreement" link
      final agreementLink = find.text('User Agreement');
      await tester.ensureVisible(agreementLink);
      await tester.tap(agreementLink);
      await tester.pumpAndSettle();

      // Verify dialog is opened
      expect(find.byType(UserAgreementDialog), findsOneWidget);
      expect(find.text('User Agreement & Policy'), findsOneWidget);
      expect(find.text('QuiteTime – Smart Sound Automation.'), findsOneWidget);
      expect(find.text('1. Acceptance of Terms'), findsOneWidget);

      // Tap "Accept & Agree"
      final acceptBtn = find.widgetWithText(FilledButton, 'Accept & Agree');
      await tester.ensureVisible(acceptBtn);
      await tester.tap(acceptBtn);
      await tester.pumpAndSettle();

      // Dialog closed and checkbox is now checked!
      expect(find.byType(UserAgreementDialog), findsNothing);
      final checkboxFinder = find.byKey(const Key('agreement_policy_checkbox'));
      await tester.ensureVisible(checkboxFinder);
      final checkbox = tester.widget<Checkbox>(checkboxFinder);
      expect(checkbox.value, isTrue);

      // Now tap Continue as Guest -> Should successfully navigate to Home!
      final guestBtn = find.text('Continue as Guest (Demo Mode)');
      await tester.ensureVisible(guestBtn);
      await tester.tap(guestBtn);
      await tester.pumpAndSettle();

      // Verify HomePage is displayed with 4-tab navigation
      expect(find.text('Home'), findsWidgets);
      expect(find.text('Routines'), findsWidgets);
      expect(find.text('Places'), findsWidgets);
      expect(find.text('Protection'), findsWidgets);
    });
  });
}
