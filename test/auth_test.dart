import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silencesync/features/auth/data/auth_repository.dart';
import 'package:silencesync/features/auth/domain/models/user_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UserModel Unit Tests', () {
    test('computes initials correctly from multi-word and single-word names', () {
      final user1 = UserModel(
        id: 'u1',
        email: 'om.wagh@example.com',
        displayName: 'Om Wagh',
        createdAt: DateTime.now(),
      );
      expect(user1.initials, equals('OW'));

      final user2 = UserModel(
        id: 'u2',
        email: 'alex@example.com',
        displayName: 'Alex',
        createdAt: DateTime.now(),
      );
      expect(user2.initials, equals('A'));

      final user3 = UserModel(
        id: 'u3',
        email: 'sam@example.com',
        displayName: '',
        createdAt: DateTime.now(),
      );
      expect(user3.initials, equals('S'));
    });

    test('serializes and deserializes UserModel correctly', () {
      final now = DateTime(2026, 10, 14, 18, 0);
      final user = UserModel(
        id: 'u_101',
        email: 'sync@example.com',
        displayName: 'Silent Sync',
        isAnonymous: false,
        createdAt: now,
      );

      final json = user.toJson();
      final fromJson = UserModel.fromJson(json);

      expect(fromJson.id, equals(user.id));
      expect(fromJson.email, equals(user.email));
      expect(fromJson.displayName, equals(user.displayName));
      expect(fromJson.isAnonymous, isFalse);
    });
  });

  group('AuthRepository Offline Session Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      AuthRepository().resetForTesting();
    });

    tearDown(() {
      AuthRepository().resetForTesting();
    });

    test('signs up user and persists session', () async {
      final repo = AuthRepository();
      await repo.initialize();

      expect(repo.isAuthenticated, isFalse);

      final user = await repo.signUp(
        email: 'tester@silencesync.com',
        password: 'password123',
        name: 'Test Pilot',
      );

      expect(repo.isAuthenticated, isTrue);
      expect(repo.currentUser?.displayName, equals('Test Pilot'));
      expect(repo.currentUser?.email, equals('tester@silencesync.com'));
      expect(user.id, startsWith('user_'));

      // Sign out
      await repo.signOut();
      expect(repo.isAuthenticated, isFalse);
      expect(repo.currentUser, isNull);
    });

    test('email-link registration saves pending state without password, prevents login until verified & password set, and completes flow', () async {
      final repo = AuthRepository();
      await repo.initialize();

      expect(repo.isAuthenticated, isFalse);

      // Step 1: Initiate registration with Name and Email only (no password stored)
      final pending = await repo.initiateRegistration(
        name: 'Om Wagh',
        email: 'om.wagh@silencesync.com',
      );
      final firstLink = repo.lastOfflineVerificationLinkForTesting;

      expect(pending.name, equals('Om Wagh'));
      expect(pending.email, equals('om.wagh@silencesync.com'));
      expect(pending.status, equals(PendingRegistrationStatus.pendingVerification));
      expect(pending.alreadyVerified, isFalse);
      expect(pending.toJson().containsKey('password'), isFalse);
      expect(pending.toJson().containsKey('samplePassword'), isFalse);
      expect(firstLink, isNotNull);
      expect(repo.pendingRegistration, isNotNull);
      expect(repo.isAuthenticated, isFalse);

      // Cannot complete password setup before verifying email link
      await expectLater(
        () => repo.completeRegistrationWithPassword(
          newPassword: 'MyStrongSecretPassword#2026',
        ),
        throwsA(predicate((e) => e.toString().contains('verify your email link'))),
      );

      // Cannot sign in while verification is pending
      await expectLater(
        () => repo.signIn(
          email: 'om.wagh@silencesync.com',
          password: 'MyStrongSecretPassword#2026',
        ),
        throwsA(predicate((e) => e.toString().contains('verify your email'))),
      );

      // Repeated request within cooldown throttles cleanly without error
      final throttled = await repo.initiateRegistration(
        name: 'Om Wagh',
        email: 'OM.WAGH@silencesync.com',
      );
      expect(throttled.linkRecentlySent, isTrue);
      expect(repo.lastOfflineVerificationLinkForTesting, equals(firstLink));

      // Resending after cooldown issues a new link and invalidates the old link
      repo.clearResendCooldownForTesting();
      final resent = await repo.resendVerificationEmail();
      final secondLink = repo.lastOfflineVerificationLinkForTesting;
      expect(resent.linkRecentlySent, isFalse);
      expect(secondLink, isNotNull);
      expect(secondLink, isNot(equals(firstLink)));

      // Old superseded link is rejected
      await expectLater(
        () => repo.verifyEmailLink(
          link: firstLink!,
          email: 'om.wagh@silencesync.com',
        ),
        throwsA(predicate((e) => e.toString().contains('no longer valid'))),
      );

      // Verify the latest link -> transitions to verifiedAwaitingPassword, STILL not logged in
      final verified = await repo.verifyEmailLink(
        link: secondLink!,
        email: 'om.wagh@silencesync.com',
      );
      expect(verified, isTrue);
      expect(repo.isAuthenticated, isFalse);
      expect(repo.hasPendingPasswordSetup, isTrue);

      // Reusing the same link is rejected
      await expectLater(
        () => repo.verifyEmailLink(
          link: secondLink,
          email: 'om.wagh@silencesync.com',
        ),
        throwsA(predicate((e) => e.toString().contains('already been used'))),
      );

      // Cannot sign in until password setup finishes
      await expectLater(
        () => repo.signIn(
          email: 'om.wagh@silencesync.com',
          password: 'MyStrongSecretPassword#2026',
        ),
        throwsA(predicate((e) => e.toString().contains('finish setting your password'))),
      );

      // Weak password rejected
      await expectLater(
        () => repo.completeRegistrationWithPassword(newPassword: '123'),
        throwsA(predicate((e) => e.toString().contains('at least 6 characters'))),
      );

      // Step 2: Set personal password -> completes registration & logs in
      final completedUser = await repo.completeRegistrationWithPassword(
        newPassword: 'MyStrongSecretPassword#2026',
      );

      expect(repo.isAuthenticated, isTrue);
      expect(completedUser.displayName, equals('Om Wagh'));
      expect(completedUser.email, equals('om.wagh@silencesync.com'));
      expect(repo.pendingRegistration, isNull);

      // Sign out and verify password login works (wrong password rejected)
      await repo.signOut();
      expect(repo.isAuthenticated, isFalse);

      await expectLater(
        () => repo.signIn(
          email: 'om.wagh@silencesync.com',
          password: 'WrongPassword#999',
        ),
        throwsA(predicate((e) => e.toString().contains('Incorrect password'))),
      );

      final loggedIn = await repo.signIn(
        email: 'om.wagh@silencesync.com',
        password: 'MyStrongSecretPassword#2026',
      );
      expect(loggedIn.email, equals('om.wagh@silencesync.com'));
      expect(repo.isAuthenticated, isTrue);
    });

    test('handles ineligible email, invalid link, expired link, and persistence without auto-login', () async {
      final repo = AuthRepository();
      await repo.initialize();

      // Eligibility checker rejects non-approved emails
      repo.setEligibilityChecker((email) async => email.endsWith('@approved.org'));
      await expectLater(
        () => repo.initiateRegistration(
          name: 'Blocked User',
          email: 'user@other.com',
        ),
        throwsA(predicate((e) => e.toString().contains('not eligible'))),
      );
      expect(repo.pendingRegistration, isNull);

      // Approved email succeeds and persists pending state
      await repo.initiateRegistration(
        name: 'Approved User',
        email: 'member@approved.org',
      );
      final link = repo.lastOfflineVerificationLinkForTesting!;

      // Invalid link rejected
      await expectLater(
        () => repo.verifyEmailLink(
          link: 'https://example.com/not-a-link',
          email: 'member@approved.org',
        ),
        throwsA(predicate((e) => e.toString().contains('invalid'))),
      );

      // Expired link rejected
      repo.expireOfflineTokenForTesting('member@approved.org');
      await expectLater(
        () => repo.verifyEmailLink(
          link: link,
          email: 'member@approved.org',
        ),
        throwsA(predicate((e) => e.toString().contains('expired'))),
      );

      // Re-initializing restores pending state WITHOUT auto-logging in
      final savedPrefs = await SharedPreferences.getInstance();
      expect(savedPrefs.getString('silencesync_pending_registration'), isNotNull);
      repo.resetForTesting();
      await repo.initialize();
      expect(repo.isAuthenticated, isFalse);
      expect(repo.pendingRegistration?.email, equals('member@approved.org'));
    });

    test('signs in with Google and produces authenticated session', () async {
      final repo = AuthRepository();
      await repo.initialize();

      final googleUser = await repo.signInWithGoogle();
      expect(googleUser, isNotNull);
      expect(repo.isAuthenticated, isTrue);
      expect(googleUser?.email, contains('google'));
      expect(repo.currentUser?.displayName, equals('Google User'));
    });

    test('signs in as guest and produces guest session with isGuest true', () async {
      final repo = AuthRepository();
      await repo.initialize();

      expect(repo.isGuest, isFalse);

      final guest = await repo.signInAsGuest();
      expect(repo.isAuthenticated, isTrue);
      expect(guest.isAnonymous, isTrue);
      expect(repo.isGuest, isTrue);
      expect(guest.displayName, equals('Guest User'));

      await repo.signOut();
      expect(repo.isGuest, isFalse);
    });
  });
}
