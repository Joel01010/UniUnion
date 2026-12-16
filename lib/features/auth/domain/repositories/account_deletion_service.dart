import 'auth_service.dart';

/// Permanently deletes the signed-in user's account and the content they
/// own (Google Play account-deletion requirement).
///
/// Deleted: the user's listings, lost & found posts and their photos in
/// Storage, empty-class posts, block list and profile document, then the
/// Firebase Auth account itself. Chat messages are NOT deleted (Firestore
/// rules forbid it): messages the user sent stay visible to the recipient.
abstract class AccountDeletionService {
  /// [passwordPrompt] is used only if an email/password account must
  /// re-authenticate. [onProgress] receives a short, user-facing step label.
  Future<void> deleteAccount({
    required PasswordPrompt passwordPrompt,
    void Function(String step)? onProgress,
  });
}
