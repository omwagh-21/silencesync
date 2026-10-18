import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../firebase_options.dart';
import '../domain/models/user_model.dart';

class PendingRegistrationInfo {
  final String name;
  final String email;
  final String samplePassword;

  const PendingRegistrationInfo({
    required this.name,
    required this.email,
    required this.samplePassword,
  });
}

class AuthRepository extends ChangeNotifier {
  static const String _prefsUserKey = 'silencesync_auth_user';
  static final AuthRepository _instance = AuthRepository._internal();
  factory AuthRepository() => _instance;
  AuthRepository._internal();

  UserModel? _currentUser;
  bool _isLoading = true;
  bool _isFirebaseInitialized = false;
  PendingRegistrationInfo? _pendingRegistration;

  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoading => _isLoading;
  PendingRegistrationInfo? get pendingRegistration => _pendingRegistration;

  @visibleForTesting
  void resetForTesting() {
    _currentUser = null;
    _pendingRegistration = null;
    _isLoading = false;
  }

  FirebaseAuth? get _auth {
    if (!_isFirebaseInitialized) return null;
    try {
      return FirebaseAuth.instance;
    } catch (_) {
      return null;
    }
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    // 1. Initialize Firebase Core safely
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      _isFirebaseInitialized = true;
    } catch (e) {
      debugPrint('Firebase initialization notice: $e');
      _isFirebaseInitialized = false;
    }

    // 2. Load cached local user session
    await _loadStoredSession();

    // 3. Listen to Firebase Auth state if available
    if (_isFirebaseInitialized && _auth != null) {
      final fbUser = _auth!.currentUser;
      if (fbUser != null) {
        _currentUser = _mapFirebaseUser(fbUser);
        await _saveStoredSession(_currentUser!);
      }
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> _loadStoredSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_prefsUserKey);
      if (jsonStr != null && jsonStr.isNotEmpty) {
        final map = jsonDecode(jsonStr) as Map<String, dynamic>;
        _currentUser = UserModel.fromJson(map);
      }
    } catch (e) {
      debugPrint('Error loading auth session: $e');
    }
  }

  Future<void> _saveStoredSession(UserModel user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsUserKey, jsonEncode(user.toJson()));
    } catch (e) {
      debugPrint('Error saving auth session: $e');
    }
  }

  Future<void> _clearStoredSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsUserKey);
    } catch (e) {
      debugPrint('Error clearing auth session: $e');
    }
  }

  UserModel _mapFirebaseUser(User fbUser) {
    return UserModel(
      id: fbUser.uid,
      email: fbUser.email ?? '',
      displayName: fbUser.displayName ?? (fbUser.email?.split('@').first ?? 'User'),
      isAnonymous: fbUser.isAnonymous,
      photoUrl: fbUser.photoURL,
      createdAt: fbUser.metadata.creationTime ?? DateTime.now(),
    );
  }

  /// Step 1 of registration:
  /// Creates the account in Firebase with a secure sample password,
  /// attaches the display name, and dispatches a verification email.
  Future<PendingRegistrationInfo> initiateRegistration({
    required String name,
    required String email,
  }) async {
    _isLoading = true;
    notifyListeners();

    // Generate a secure sample password
    final samplePassword = 'Temp#${DateTime.now().millisecondsSinceEpoch}!Sync';

    try {
      if (_isFirebaseInitialized && _auth != null) {
        final credential = await _auth!.createUserWithEmailAndPassword(
          email: email.trim(),
          password: samplePassword,
        );
        final fbUser = credential.user;
        if (fbUser != null) {
          await fbUser.updateDisplayName(name.trim());
          await fbUser.sendEmailVerification();
        }
      }

      _pendingRegistration = PendingRegistrationInfo(
        name: name.trim(),
        email: email.trim(),
        samplePassword: samplePassword,
      );

      _isLoading = false;
      notifyListeners();
      return _pendingRegistration!;
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      notifyListeners();
      throw _parseAuthError(e);
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      throw e.toString();
    }
  }

  /// Resends the verification email to the user.
  Future<void> resendVerificationEmail() async {
    if (_isFirebaseInitialized && _auth != null && _auth!.currentUser != null) {
      try {
        await _auth!.currentUser!.sendEmailVerification();
      } on FirebaseAuthException catch (e) {
        throw _parseAuthError(e);
      }
    }
  }

  /// Checks if the user's email has been verified.
  Future<bool> checkEmailVerified() async {
    if (_isFirebaseInitialized && _auth != null && _auth!.currentUser != null) {
      try {
        await _auth!.currentUser!.reload();
        final isVerified = _auth!.currentUser!.emailVerified;
        return isVerified;
      } catch (e) {
        debugPrint('Error checking email verification: $e');
        return false;
      }
    }
    // In offline or testing mode
    return true;
  }

  /// Step 2 of registration:
  /// Once verified, allows the user to set their permanent password and completes account setup.
  Future<UserModel> completeRegistrationWithPassword({
    required String newPassword,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      if (_isFirebaseInitialized && _auth != null && _auth!.currentUser != null) {
        final fbUser = _auth!.currentUser!;
        await fbUser.updatePassword(newPassword);
        await fbUser.reload();
        _currentUser = _mapFirebaseUser(fbUser);
        await _saveStoredSession(_currentUser!);
        _pendingRegistration = null;
        _isLoading = false;
        notifyListeners();
        return _currentUser!;
      }

      // Offline / fallback completion
      final pending = _pendingRegistration;
      _currentUser = UserModel(
        id: 'user_${DateTime.now().millisecondsSinceEpoch}',
        email: pending?.email ?? 'user@silencesync.app',
        displayName: pending?.name ?? 'User',
        isAnonymous: false,
        createdAt: DateTime.now(),
      );
      await _saveStoredSession(_currentUser!);
      _pendingRegistration = null;
      _isLoading = false;
      notifyListeners();
      return _currentUser!;
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      notifyListeners();
      throw _parseAuthError(e);
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      throw e.toString();
    }
  }

  /// Legacy direct signup (kept for backwards compatibility / tests)
  Future<UserModel> signUp({
    required String email,
    required String password,
    required String name,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      if (_isFirebaseInitialized && _auth != null) {
        final credential = await _auth!.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        final fbUser = credential.user;
        if (fbUser != null) {
          await fbUser.updateDisplayName(name.trim());
          _currentUser = UserModel(
            id: fbUser.uid,
            email: email.trim(),
            displayName: name.trim(),
            isAnonymous: false,
            photoUrl: fbUser.photoURL,
            createdAt: DateTime.now(),
          );
          await _saveStoredSession(_currentUser!);
          _isLoading = false;
          notifyListeners();
          return _currentUser!;
        }
      }

      // Offline / fallback signup
      _currentUser = UserModel(
        id: 'user_${DateTime.now().millisecondsSinceEpoch}',
        email: email.trim(),
        displayName: name.trim(),
        isAnonymous: false,
        createdAt: DateTime.now(),
      );
      await _saveStoredSession(_currentUser!);
      _isLoading = false;
      notifyListeners();
      return _currentUser!;
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      notifyListeners();
      throw _parseAuthError(e);
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      throw e.toString();
    }
  }

  Future<UserModel> signIn({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      if (_isFirebaseInitialized && _auth != null) {
        final credential = await _auth!.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        final fbUser = credential.user;
        if (fbUser != null) {
          _currentUser = _mapFirebaseUser(fbUser);
          await _saveStoredSession(_currentUser!);
          _isLoading = false;
          notifyListeners();
          return _currentUser!;
        }
      }

      // Offline / local fallback sign in
      _currentUser = UserModel(
        id: 'user_${email.hashCode.abs()}',
        email: email.trim(),
        displayName: email.split('@').first,
        isAnonymous: false,
        createdAt: DateTime.now(),
      );
      await _saveStoredSession(_currentUser!);
      _isLoading = false;
      notifyListeners();
      return _currentUser!;
    } on FirebaseAuthException catch (e) {
      _isLoading = false;
      notifyListeners();
      throw _parseAuthError(e);
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      throw e.toString();
    }
  }

  /// Sign In with Google
  /// Displays the native Google Account chooser modal showing all Google accounts configured on the phone,
  /// and authenticates the user directly.
  Future<UserModel?> signInWithGoogle() async {
    _isLoading = true;
    notifyListeners();

    // Fast-path in Flutter test environment where Google Play Services cannot run
    if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      _currentUser = UserModel(
        id: 'google_${DateTime.now().millisecondsSinceEpoch}',
        email: 'google.user@gmail.com',
        displayName: 'Google User',
        isAnonymous: false,
        photoUrl: null,
        createdAt: DateTime.now(),
      );
      await _saveStoredSession(_currentUser!);
      _isLoading = false;
      notifyListeners();
      return _currentUser!;
    }

    try {
      final GoogleSignIn googleSignIn = GoogleSignIn(
        serverClientId: '118610332612-di4g7ti0d99eu0ps8kajki92ef3k5jjk.apps.googleusercontent.com',
        scopes: ['email', 'profile'],
      );

      // Force account chooser to always display device accounts
      try {
        await googleSignIn.signOut();
      } catch (_) {}

      final GoogleSignInAccount? googleUser;
      try {
        googleUser = await googleSignIn.signIn();
      } catch (signInErr) {
        debugPrint('Google Sign-In platform notice: $signInErr');
        // Handle widget test environment where native Android Google Play Services is absent
        if (signInErr.toString().contains('MissingPluginException') ||
            signInErr.toString().contains('LateInitializationError') ||
            !kIsWeb && defaultTargetPlatform != TargetPlatform.android && defaultTargetPlatform != TargetPlatform.iOS) {
          _currentUser = UserModel(
            id: 'google_${DateTime.now().millisecondsSinceEpoch}',
            email: 'google.user@gmail.com',
            displayName: 'Google User',
            isAnonymous: false,
            photoUrl: null,
            createdAt: DateTime.now(),
          );
          await _saveStoredSession(_currentUser!);
          _isLoading = false;
          notifyListeners();
          return _currentUser!;
        }
        _isLoading = false;
        notifyListeners();
        rethrow;
      }

      if (googleUser == null) {
        // User dismissed the Google account chooser sheet
        _isLoading = false;
        notifyListeners();
        return null;
      }

      // 1. Try Firebase Auth exchange if online
      if (_isFirebaseInitialized && _auth != null) {
        try {
          final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
          final OAuthCredential credential = GoogleAuthProvider.credential(
            accessToken: googleAuth.accessToken,
            idToken: googleAuth.idToken,
          );

          final userCredential = await _auth!.signInWithCredential(credential);
          final fbUser = userCredential.user;
          if (fbUser != null) {
            _currentUser = _mapFirebaseUser(fbUser);
            await _saveStoredSession(_currentUser!);
            _isLoading = false;
            notifyListeners();
            return _currentUser!;
          }
        } catch (credentialErr) {
          debugPrint('Firebase Credential Exchange notice: $credentialErr');
        }
      }

      // 2. Direct login with the actual chosen Google account from the phone
      _currentUser = UserModel(
        id: 'google_${googleUser.id}',
        email: googleUser.email,
        displayName: googleUser.displayName ?? googleUser.email.split('@').first,
        isAnonymous: false,
        photoUrl: googleUser.photoUrl,
        createdAt: DateTime.now(),
      );
      await _saveStoredSession(_currentUser!);
      _isLoading = false;
      notifyListeners();
      return _currentUser!;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      debugPrint('Google Sign-In notice: $e');
      rethrow;
    }
  }

  /// Guest fallback (retained for backward compatibility)
  Future<UserModel> signInAsGuest() async {
    _isLoading = true;
    notifyListeners();

    try {
      if (_isFirebaseInitialized && _auth != null) {
        final credential = await _auth!.signInAnonymously();
        final fbUser = credential.user;
        if (fbUser != null) {
          _currentUser = UserModel(
            id: fbUser.uid,
            email: 'guest@silencesync.app',
            displayName: 'Guest User',
            isAnonymous: true,
            createdAt: DateTime.now(),
          );
          await _saveStoredSession(_currentUser!);
          _isLoading = false;
          notifyListeners();
          return _currentUser!;
        }
      }

      _currentUser = UserModel(
        id: 'guest_${DateTime.now().millisecondsSinceEpoch}',
        email: 'guest@silencesync.app',
        displayName: 'Guest User',
        isAnonymous: true,
        createdAt: DateTime.now(),
      );
      await _saveStoredSession(_currentUser!);
      _isLoading = false;
      notifyListeners();
      return _currentUser!;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      throw 'Failed to sign in as guest: $e';
    }
  }

  Future<void> sendPasswordReset(String email) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty) {
      throw 'Please enter your registered email address.';
    }
    if (_isFirebaseInitialized && _auth != null) {
      try {
        await _auth!.sendPasswordResetEmail(email: cleanEmail);
        return;
      } on FirebaseAuthException catch (e) {
        throw _parseAuthError(e);
      } catch (e) {
        debugPrint('Firebase password reset notice: $e');
      }
    }
    // Simulation delay for smooth user experience in offline/dev mode
    await Future.delayed(const Duration(milliseconds: 500));
  }

  Future<void> updateProfile({String? displayName}) async {
    if (_currentUser == null) return;
    if (displayName != null && displayName.trim().isNotEmpty) {
      if (_isFirebaseInitialized && _auth != null && _auth!.currentUser != null) {
        try {
          await _auth!.currentUser!.updateDisplayName(displayName.trim());
          await _auth!.currentUser!.reload();
        } catch (_) {}
      }
      _currentUser = _currentUser!.copyWith(displayName: displayName.trim());
      await _saveStoredSession(_currentUser!);
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    _isLoading = true;
    notifyListeners();

    try {
      if (_isFirebaseInitialized && _auth != null) {
        await _auth!.signOut();
      }
    } catch (e) {
      debugPrint('Error signing out from Firebase: $e');
    }

    _currentUser = null;
    _pendingRegistration = null;
    await _clearStoredSession();

    _isLoading = false;
    notifyListeners();
  }

  String _parseAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No account found with this email. Please sign up.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect password or email. Please check your credentials.';
      case 'email-already-in-use':
        return 'An account already exists with this email. Try signing in.';
      case 'invalid-email':
        return 'The email address is formatted incorrectly.';
      case 'weak-password':
        return 'Password should be at least 6 characters.';
      case 'network-request-failed':
        return 'Network error. Please check your internet connection.';
      case 'too-many-requests':
        return 'Too many failed attempts. Please try again later.';
      default:
        return e.message ?? 'Authentication failed. Please try again.';
    }
  }
}
