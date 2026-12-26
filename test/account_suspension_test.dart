import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silencesync/features/auth/data/auth_repository.dart';
import 'package:silencesync/features/auth/presentation/login_screen.dart';
import 'package:silencesync/features/auth/presentation/widgets/account_suspended_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthRepository().resetForTesting();
  });

  group('Account Suspension Unit Tests', () {
    test('markAccountSuspended clears session and sets suspension properties', () async {
      final repo = AuthRepository();
      await repo.initialize();

      // Sign in user
      await repo.signIn(email: 'user@silencesync.com', password: 'password123');
      expect(repo.isAuthenticated, isTrue);

      // Admin deletes user from Firebase
      await repo.markAccountSuspended(
        email: 'user@silencesync.com',
        reason: 'Your account has been suspended.',
      );

      expect(repo.isAuthenticated, isFalse);
      expect(repo.currentUser, isNull);
      expect(repo.isAccountSuspended, isTrue);
      expect(repo.suspendedEmail, equals('user@silencesync.com'));
      expect(repo.suspensionMessage, equals('Your account has been suspended.'));
      expect(repo.isEmailSuspended('user@silencesync.com'), isTrue);
      expect(repo.isEmailSuspended('USER@silencesync.com'), isTrue); // case-insensitive
    });

    test('signIn with suspended email throws Your account has been suspended', () async {
      final repo = AuthRepository();
      await repo.initialize();

      // Mark account suspended
      await repo.markAccountSuspended(email: 'deleted@silencesync.com');

      // Attempting to sign in
      expect(
        () => repo.signIn(email: 'deleted@silencesync.com', password: 'anypassword'),
        throwsA(predicate((e) => e.toString().contains('Your account has been suspended.'))),
      );
    });

    test('clearSuspensionState resets suspension flags', () async {
      final repo = AuthRepository();
      await repo.markAccountSuspended(email: 'test@example.com');
      expect(repo.isAccountSuspended, isTrue);

      repo.clearSuspensionState();
      expect(repo.isAccountSuspended, isFalse);
      expect(repo.suspendedEmail, isNull);
    });

    test('verifyAccountStatus detects suspended user and revokes session', () async {
      final repo = AuthRepository();
      await repo.initialize();

      // Sign in
      await repo.signIn(email: 'active@silencesync.com', password: 'password123');
      expect(repo.isAuthenticated, isTrue);

      // Add to suspended list
      await repo.markAccountSuspended(email: 'active@silencesync.com');

      final valid = await repo.verifyAccountStatus();
      expect(valid, isFalse);
      expect(repo.isAccountSuspended, isTrue);
      expect(repo.isAuthenticated, isFalse);
    });
  });

  group('Account Suspension Widget Tests', () {
    testWidgets('AccountSuspendedDialog displays suspended message and details', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AccountSuspendedDialog(
              email: 'deleted_user@silencesync.com',
              reason: 'Your account has been suspended.',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Account Suspended'), findsOneWidget);
      expect(find.text('Your account has been suspended.'), findsOneWidget);
      expect(find.textContaining('deleted_user@silencesync.com'), findsOneWidget);
      expect(find.text('Back to Sign In'), findsOneWidget);
    });

    testWidgets('LoginScreen displays Account Suspended banner when repository is suspended', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final repo = AuthRepository();
      await repo.markAccountSuspended(
        email: 'banned@silencesync.com',
        reason: 'Your account has been suspended.',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(authRepository: repo),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Account Suspended'), findsOneWidget);
      expect(find.text('Your account has been suspended.'), findsOneWidget);
      expect(find.text('banned@silencesync.com'), findsOneWidget);
    });
  });
}

