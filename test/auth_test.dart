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

    test('initiates registration with sample password, verifies email and sets final password', () async {
      final repo = AuthRepository();
      await repo.initialize();

      expect(repo.isAuthenticated, isFalse);

      // Step 1: Initiate registration with Name and Email only
      final pending = await repo.initiateRegistration(
        name: 'Om Wagh',
        email: 'om.wagh@silencesync.com',
      );

      expect(pending.name, equals('Om Wagh'));
      expect(pending.email, equals('om.wagh@silencesync.com'));
      expect(pending.samplePassword, startsWith('Temp#'));
      expect(repo.pendingRegistration, isNotNull);

      // Verify email check
      final isVerified = await repo.checkEmailVerified();
      expect(isVerified, isTrue);

      // Step 2: Complete registration with user's permanent password
      final completedUser = await repo.completeRegistrationWithPassword(
        newPassword: 'MyStrongSecretPassword#2026',
      );

      expect(repo.isAuthenticated, isTrue);
      expect(completedUser.displayName, equals('Om Wagh'));
      expect(completedUser.email, equals('om.wagh@silencesync.com'));
      expect(repo.pendingRegistration, isNull);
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
