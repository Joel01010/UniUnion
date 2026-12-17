/// App-wide configuration shared across features.
///
/// Replace every value marked TODO before submitting to the Play Store.
class AppConfig {
  AppConfig._();

  /// Email domain allowed to sign in.
  static const String allowedEmailDomain = 'vitstudent.ac.in';

  /// Demo account for Google Play reviewers (Play Console > App content >
  /// App access). Create it in Firebase Console > Authentication with
  /// email/password RIGHT AWAY: until it exists, anyone could sign up with
  /// this address in the app. Firestore and Storage rules allow this exact
  /// address too, and exempt it from email verification (it has no inbox).
  /// If you change it, change it in firebase/firestore.rules and
  /// firebase/storage.rules (`isReviewer()`) as well.
  // TODO: replace with the reviewer address you actually create.
  static const String reviewerDemoEmail = 'play-reviewer@uniunion.app';

  /// True when [email] may use the app.
  static bool isAllowedEmail(String email) {
    final e = email.trim().toLowerCase();
    return e.endsWith('@$allowedEmailDomain') || e == reviewerDemoEmail;
  }

  // TODO: host the files in docs/ (GitHub Pages or Firebase Hosting) and
  // put the final URLs here.
  static const String privacyPolicyUrl =
      'https://example.com/uniunion/privacy-policy.html';
  static const String termsOfUseUrl =
      'https://example.com/uniunion/terms.html';
  static const String accountDeletionUrl =
      'https://example.com/uniunion/delete-account.html';

  // TODO: a support inbox you control.
  static const String supportEmail = 'support@example.com';
}
