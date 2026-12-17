import 'package:flutter_test/flutter_test.dart';
import 'package:vit_chennai_student_utility/core/auth/verification_redirect.dart';

void main() {
  String? redirect(String path, {bool verified = false, bool prompt = false}) =>
      emailVerificationRedirect(
          path: path, isVerified: verified, showPromptAfterSignUp: prompt);

  test('unverified users can browse', () {
    for (final path in ['/lending', '/lending/details', '/locator', '/refind', '/profile', '/chats', '/chats/abc']) {
      expect(redirect(path), isNull, reason: path);
    }
  });

  test('unverified users are sent to verify instead of create screens', () {
    for (final path in verifiedOnlyRoutes) {
      expect(redirect(path), verifyEmailRoute, reason: path);
    }
    expect(verifiedOnlyRoutes, containsAll(['/lending/create', '/locator/create', '/refind/create']));
  });

  test('verified users go anywhere', () {
    for (final path in [...verifiedOnlyRoutes, '/lending', '/login']) {
      expect(redirect(path, verified: true, prompt: true), isNull, reason: path);
    }
  });

  test('right after sign-up the verify screen is shown once', () {
    expect(redirect('/lending', prompt: true), verifyEmailRoute);
    expect(redirect('/login', prompt: true), verifyEmailRoute);
    expect(redirect(verifyEmailRoute, prompt: true), isNull);
  });

  test('no redirect loop on the verify screen', () {
    expect(redirect(verifyEmailRoute), isNull);
  });
}
