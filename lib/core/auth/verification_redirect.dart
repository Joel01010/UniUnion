/// Route of the "verify your email" screen.
const String verifyEmailRoute = '/verify-email';

/// Routes that create content other students see. Users whose email is not
/// verified are sent to [verifyEmailRoute] instead (the Firestore and Storage
/// rules would reject the write anyway).
const Set<String> verifiedOnlyRoutes = {
  '/lending/create',
  '/locator/create',
  '/refind/create',
};

/// Router redirect for a signed-in user, or null to stay on [path].
///
/// - Right after an email/password sign-up ([showPromptAfterSignUp]) an
///   unverified user is shown [verifyEmailRoute] once, whatever the target.
/// - Unverified users can browse, but [verifiedOnlyRoutes] go to
///   [verifyEmailRoute].
String? emailVerificationRedirect({
  required String path,
  required bool isVerified,
  required bool showPromptAfterSignUp,
}) {
  if (isVerified || path == verifyEmailRoute) return null;
  if (showPromptAfterSignUp) return verifyEmailRoute;
  if (verifiedOnlyRoutes.contains(path)) return verifyEmailRoute;
  return null;
}
