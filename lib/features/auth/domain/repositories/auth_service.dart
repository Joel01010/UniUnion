import 'package:firebase_auth/firebase_auth.dart';

/// Returns the user's password, or null if they cancelled the prompt.
typedef PasswordPrompt = Future<String?> Function();

abstract class AuthService {
  Stream<User?> get authStateChanges;
  User? get currentUser;
  Future<void> signInWithGoogle();
  Future<void> signInWithEmailAndPassword(String email, String password);
  Future<void> signUpWithEmailAndPassword(String email, String password);
  Future<void> signOut();

  /// Proves the user's identity again before a sensitive operation such as
  /// account deletion. Google accounts go through Google Sign-In again;
  /// email/password accounts are asked for their password via
  /// [passwordPrompt]. Throws [ReauthenticationCancelledException] if the
  /// user backs out.
  Future<void> reauthenticate({required PasswordPrompt passwordPrompt});

  /// Deletes the signed-in Firebase Auth user and signs out of Google.
  /// Throws [RecentLoginRequiredException] when Firebase requires a fresh
  /// sign-in first (call [reauthenticate], then retry).
  Future<void> deleteCurrentUser();
}

class ReauthenticationCancelledException implements Exception {
  const ReauthenticationCancelledException();
  @override
  String toString() => 'Re-authentication was cancelled.';
}

class RecentLoginRequiredException implements Exception {
  const RecentLoginRequiredException();
  @override
  String toString() => 'Please sign in again to continue.';
}
