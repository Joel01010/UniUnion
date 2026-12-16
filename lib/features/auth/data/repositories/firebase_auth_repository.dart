import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:vit_chennai_student_utility/core/config/app_config.dart';
import 'package:vit_chennai_student_utility/features/profile/data/repositories/user_repository.dart';
import '../../domain/repositories/auth_service.dart';

class FirebaseAuthRepository implements AuthService {
  final FirebaseAuth _firebaseAuth;
  final GoogleSignIn _googleSignIn;
  final UserRepository _userRepository;

  FirebaseAuthRepository(
    this._firebaseAuth,
    this._googleSignIn, {
    UserRepository? userRepository,
  }) : _userRepository =
            userRepository ?? UserRepository(FirebaseFirestore.instance);

  static const String _restrictedMessage =
      'Access restricted to VIT Chennai students (@${AppConfig.allowedEmailDomain})';

  @override
  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  @override
  Stream<User?> get userChanges => _firebaseAuth.userChanges();

  @override
  User? get currentUser => _firebaseAuth.currentUser;

  /// Creates `users/{uid}` on first sign-in (or bumps `updatedAt`).
  /// A failure here must not block sign-in, so it is only logged.
  Future<void> _saveProfile(User? user) async {
    if (user == null) return;
    try {
      await _userRepository.saveFromAuthUser(user);
    } catch (e) {
      debugPrint('Could not save user profile: $e');
    }
  }

  @override
  Future<void> signInWithGoogle() async {
    final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return; // User canceled

    // Domain restriction check
    if (!AppConfig.isAllowedEmail(googleUser.email)) {
      await _googleSignIn.signOut();
      throw Exception(_restrictedMessage);
    }

    final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
    final OAuthCredential credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final result = await _firebaseAuth.signInWithCredential(credential);
    await _saveProfile(result.user);
  }

  @override
  Future<void> signInWithEmailAndPassword(String email, String password) async {
    // Validate domain before attempting sign-in
    if (!AppConfig.isAllowedEmail(email)) {
      throw Exception(_restrictedMessage);
    }
    try {
      final result = await _firebaseAuth.signInWithEmailAndPassword(
          email: email.trim(), password: password);
      await _saveProfile(result.user);
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'user-not-found':
          throw Exception('No account found with this email');
        case 'wrong-password':
        case 'invalid-credential':
          throw Exception('Incorrect email or password');
        case 'invalid-email':
          throw Exception('Invalid email address');
        case 'user-disabled':
          throw Exception('This account has been disabled');
        case 'too-many-requests':
          throw Exception('Too many attempts. Please try again later');
        default:
          throw Exception('Sign in failed: ${e.message}');
      }
    }
  }

  @override
  Future<void> signUpWithEmailAndPassword(String email, String password) async {
    if (!AppConfig.isAllowedEmail(email)) {
      throw Exception(
          'Registration restricted to VIT Chennai students (@${AppConfig.allowedEmailDomain})');
    }
    try {
      final result = await _firebaseAuth.createUserWithEmailAndPassword(
          email: email.trim(), password: password);
      await _saveProfile(result.user);
      // Proves the person owns the address. Until they click the link they
      // can browse but not post, chat, report or upload (see
      // firebase/firestore.rules). A failure here must not undo the
      // sign-up: the verify screen has a "Resend email" button.
      try {
        await result.user?.sendEmailVerification();
      } catch (e) {
        debugPrint('Could not send verification email: $e');
      }
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'email-already-in-use':
          throw Exception('An account already exists with this email');
        case 'weak-password':
          throw Exception('Password is too weak. Use at least 6 characters');
        case 'invalid-email':
          throw Exception('Invalid email address');
        default:
          throw Exception('Registration failed: ${e.message}');
      }
    }
  }

  @override
  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _firebaseAuth.signOut();
  }

  @override
  Future<void> sendEmailVerification() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) throw StateError('Please sign in again to continue.');
    try {
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'too-many-requests':
          throw const TooManyRequestsException();
        case 'network-request-failed':
          throw Exception('No connection. Please try again.');
        default:
          throw Exception('Could not send the email: ${e.message}');
      }
    }
  }

  @override
  Future<bool> reloadUser() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return false;
    try {
      await user.reload();
      final fresh = _firebaseAuth.currentUser;
      if (fresh == null) return false;
      if (fresh.emailVerified) {
        // The old ID token still says email_verified: false; force a new one
        // so Firestore and Storage rules let the user write right away.
        await fresh.getIdToken(true);
      }
      return fresh.emailVerified;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'too-many-requests':
          throw const TooManyRequestsException();
        case 'network-request-failed':
          throw Exception('No connection. Please try again.');
        case 'user-disabled':
          throw Exception('This account has been disabled');
        case 'user-not-found':
        case 'user-token-expired':
          throw Exception('Please sign in again to continue.');
        default:
          throw Exception('Could not check your account: ${e.message}');
      }
    }
  }

  @override
  Future<void> reauthenticate({required PasswordPrompt passwordPrompt}) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) throw StateError('Please sign in again to continue.');

    final providerIds = user.providerData.map((p) => p.providerId).toSet();
    final AuthCredential credential;

    if (providerIds.contains('google.com')) {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) throw const ReauthenticationCancelledException();
      final googleAuth = await googleUser.authentication;
      credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
    } else if (providerIds.contains('password')) {
      final email = user.email;
      if (email == null || email.isEmpty) {
        throw StateError('This account has no email address.');
      }
      final password = await passwordPrompt();
      if (password == null || password.isEmpty) {
        throw const ReauthenticationCancelledException();
      }
      credential = EmailAuthProvider.credential(email: email, password: password);
    } else {
      throw StateError('Please sign out, sign in again and retry.');
    }

    try {
      await user.reauthenticateWithCredential(credential);
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'wrong-password':
        case 'invalid-credential':
          throw Exception('Incorrect password');
        case 'user-mismatch':
          throw Exception(
              'Please choose the same account you are signed in with');
        case 'too-many-requests':
          throw Exception('Too many attempts. Please try again later');
        default:
          throw Exception('Could not verify your identity: ${e.message}');
      }
    }
  }

  @override
  Future<void> deleteCurrentUser() async {
    final user = _firebaseAuth.currentUser;
    if (user == null) return;
    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        throw const RecentLoginRequiredException();
      }
      rethrow;
    }
    try {
      await _googleSignIn.signOut();
    } catch (_) {
      // Not signed in with Google; nothing to do.
    }
  }
}
