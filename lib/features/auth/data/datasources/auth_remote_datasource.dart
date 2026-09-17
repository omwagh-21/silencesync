import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthRemoteDataSource {
  final FirebaseAuth firebaseAuth;

  AuthRemoteDataSource({
    required this.firebaseAuth,
  });

  Future<User> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      final credential = await firebaseAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        throw FirebaseAuthException(
          code: 'user-not-created',
          message: 'Account could not be created.',
        );
      }

      await user.updateDisplayName(name.trim());
      await user.sendEmailVerification();
      await user.reload();

      return firebaseAuth.currentUser!;
    } on FirebaseAuthException {
      rethrow;
    }
  }

  Future<User> login({
    required String email,
    required String password,
  }) async {
    final credential = await firebaseAuth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user;

    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'Unable to sign in.',
      );
    }

    await user.reload();

    final refreshedUser = firebaseAuth.currentUser;

    if (refreshedUser == null || !refreshedUser.emailVerified) {
      await firebaseAuth.signOut();

      throw FirebaseAuthException(
        code: 'email-not-verified',
        message: 'Verify your email before signing in.',
      );
    }

    return refreshedUser;
  }

  Future<User> signInWithGoogle() async {
    final GoogleSignIn googleSignIn = GoogleSignIn.instance;

    // Google Sign-In 7.x requires initialization.
    await googleSignIn.initialize();

    // Start Google authentication.
    final GoogleSignInAccount googleUser =
        await googleSignIn.authenticate();

    // Get the Google authentication information.
    final GoogleSignInAuthentication googleAuthentication =
        googleUser.authentication;

    // Create Firebase credential using Google ID token.
    final OAuthCredential credential = GoogleAuthProvider.credential(
      idToken: googleAuthentication.idToken,
    );

    // Sign in to Firebase.
    final UserCredential result =
        await firebaseAuth.signInWithCredential(credential);

    final User? user = result.user;

    if (user == null) {
      throw FirebaseAuthException(
        code: 'google-sign-in-failed',
        message: 'Unable to sign in with Google.',
      );
    }

    return user;
  }

  Future<void> logout() async {
    await firebaseAuth.signOut();

    // Also sign out from Google.
    await GoogleSignIn.instance.signOut();
  }
}