import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vit_chennai_student_utility/core/auth/verification_redirect.dart';
import 'providers/email_verification_provider.dart';

export 'package:vit_chennai_student_utility/core/auth/verification_redirect.dart'
    show verifyEmailRoute;

/// Returns true if the signed-in user's email is verified (or does not need
/// to be; see `isUserEmailVerified`). Otherwise shows a SnackBar with a
/// "Verify" action that opens [verifyEmailRoute] and returns false.
///
/// [action] completes "Verify your email to ...", e.g. 'send messages'.
/// Call it before the first `await` of a handler, while [context] is valid.
bool ensureEmailVerified(
  BuildContext context,
  WidgetRef ref, {
  required String action,
}) {
  if (ref.read(isEmailVerifiedProvider)) return true;
  final router = GoRouter.of(context);
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text('Verify your college email to $action.'),
    action: SnackBarAction(
      label: 'Verify',
      onPressed: () => router.push(verifyEmailRoute),
    ),
  ));
  return false;
}

/// Message for a Firestore/Storage `permission-denied` error caused by a
/// write. [isVerified] is the current value of `isEmailVerifiedProvider`.
String permissionDeniedMessage({required bool isVerified, required String fallback}) {
  return isVerified
      ? fallback
      : 'Verify your college email first, then try again.';
}
