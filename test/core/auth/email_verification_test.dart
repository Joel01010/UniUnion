import 'package:flutter_test/flutter_test.dart';
import 'package:vit_chennai_student_utility/core/auth/email_verification.dart';
import 'package:vit_chennai_student_utility/core/config/app_config.dart';

void main() {
  group('isEmailVerifiedAccount', () {
    test('verified email/password student', () {
      expect(
        isEmailVerifiedAccount(
            email: 'a@vitstudent.ac.in', emailVerified: true, providerIds: ['password']),
        isTrue,
      );
    });

    test('unverified email/password student', () {
      expect(
        isEmailVerifiedAccount(
            email: 'a@vitstudent.ac.in', emailVerified: false, providerIds: ['password']),
        isFalse,
      );
    });

    test('Google account counts as verified', () {
      expect(
        isEmailVerifiedAccount(
            email: 'a@vitstudent.ac.in', emailVerified: false, providerIds: ['google.com']),
        isTrue,
      );
    });

    test('Play reviewer account is exempt', () {
      expect(
        isEmailVerifiedAccount(email: AppConfig.reviewerDemoEmail, emailVerified: false),
        isTrue,
      );
      expect(
        isEmailVerifiedAccount(email: ' ${AppConfig.reviewerDemoEmail} ', emailVerified: false),
        isTrue,
      );
    });

    test('reviewer address in another case is not exempt (rules compare exactly)', () {
      expect(
        isEmailVerifiedAccount(
            email: AppConfig.reviewerDemoEmail.toUpperCase(), emailVerified: false),
        isFalse,
      );
    });

    test('no email', () {
      expect(isEmailVerifiedAccount(email: null, emailVerified: false), isFalse);
      expect(isEmailVerifiedAccount(email: '', emailVerified: false), isFalse);
    });
  });

  test('isUserEmailVerified is false when signed out', () {
    expect(isUserEmailVerified(null), isFalse);
  });
}
