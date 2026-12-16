import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vit_chennai_student_utility/core/auth/email_verification.dart';
import 'auth_provider.dart';

/// Whether the signed-in user may post, chat, report, block and upload: a
/// verified email, a Google account or the Play reviewer account (see
/// [isUserEmailVerified]). False when signed out.
///
/// Updates when the user signs in or out, and after
/// [EmailVerifiedNotifier.refresh] (call it after `AuthService.reloadUser`).
final isEmailVerifiedProvider =
    NotifierProvider<EmailVerifiedNotifier, bool>(EmailVerifiedNotifier.new);

class EmailVerifiedNotifier extends Notifier<bool> {
  @override
  bool build() {
    final auth = ref.watch(authServiceProvider);
    final sub = auth.userChanges.listen((user) {
      state = isUserEmailVerified(user);
    });
    ref.onDispose(sub.cancel);

    final verified = isUserEmailVerified(auth.currentUser);
    if (!verified && auth.currentUser != null) {
      // The cached user may predate a click on the link (e.g. the app was
      // restarted after verifying in the mail app). Check once, quietly.
      unawaited(_reloadQuietly());
    }
    return verified;
  }

  Future<void> _reloadQuietly() async {
    try {
      final verified = await ref.read(authServiceProvider).reloadUser();
      if (verified && ref.mounted) state = true;
    } catch (e) {
      debugPrint('Could not reload user: $e');
    }
  }

  /// Re-reads the current user, e.g. after `AuthService.reloadUser`.
  void refresh() {
    state = isUserEmailVerified(ref.read(authServiceProvider).currentUser);
  }

  /// Marks the user verified after `AuthService.reloadUser` returned true.
  void markVerified() => state = true;
}

/// Set just before an email/password sign-up so the router shows
/// /verify-email once right after the account is created. The verify screen
/// clears it.
final verifyEmailPromptProvider =
    NotifierProvider<VerifyEmailPromptNotifier, bool>(
        VerifyEmailPromptNotifier.new);

class VerifyEmailPromptNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void request() => state = true;
  void clear() => state = false;
}
