import 'package:firebase_auth/firebase_auth.dart';
import 'package:vit_chennai_student_utility/core/config/app_config.dart';

/// Whether an account counts as email-verified for posting, chatting,
/// reporting, blocking and uploading.
///
/// Mirrors `isVerifiedUser()` in firebase/firestore.rules and
/// firebase/storage.rules:
/// - accounts whose email Firebase marks as verified (clicked the link in the
///   verification email);
/// - Google sign-in accounts (Google has verified the address; Firebase sets
///   `emailVerified` for them);
/// - the Play reviewer demo account [AppConfig.reviewerDemoEmail], which the
///   owner creates by hand and which has no inbox.
bool isEmailVerifiedAccount({
  required String? email,
  required bool emailVerified,
  Iterable<String> providerIds = const [],
}) {
  if (emailVerified) return true;
  if (providerIds.contains('google.com')) return true;
  final e = email?.trim();
  return e != null && e.isNotEmpty && e == AppConfig.reviewerDemoEmail;
}

/// [isEmailVerifiedAccount] for a Firebase [User]; false when signed out.
bool isUserEmailVerified(User? user) {
  if (user == null) return false;
  try {
    return isEmailVerifiedAccount(
      email: user.email,
      emailVerified: user.emailVerified,
      providerIds: user.providerData.map((p) => p.providerId),
    );
  } catch (_) {
    // Test doubles that do not implement every User member.
    return false;
  }
}
