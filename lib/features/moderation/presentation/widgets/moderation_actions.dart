import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/email_verification_provider.dart';
import '../../../auth/presentation/require_verified_email.dart';
import '../../domain/report_target_type.dart';
import '../providers/moderation_providers.dart';
import 'report_dialog.dart';

String _friendlyError(Object e, {bool isVerified = true}) {
  final text = e.toString();
  if (text.contains('permission-denied')) {
    return permissionDeniedMessage(
        isVerified: isVerified,
        fallback: 'You do not have permission to do that.');
  }
  if (text.contains('unavailable') || text.contains('network')) {
    return 'No connection. Please try again.';
  }
  if (e is StateError) return e.message;
  if (e is ArgumentError) return '${e.message}';
  return 'Something went wrong. Please try again.';
}

/// Shows the report dialog and files the report.
///
/// Everything that needs [ref] or [context] is read before the first await, so
/// this is safe even if the calling widget is removed meanwhile.
Future<void> reportContentFlow(
  BuildContext context,
  WidgetRef ref, {
  required ReportTargetType targetType,
  required String targetId,
  required String targetOwnerId,
  String title = 'Report content',
}) async {
  // Reports need a verified email (Firestore rules).
  if (!ensureEmailVerified(context, ref, action: 'report content')) return;
  final repo = ref.read(moderationRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);
  final isVerified = ref.read(isEmailVerifiedProvider);

  final reason = await showReportDialog(context, title: title);
  if (reason == null) return;

  try {
    await repo.reportContent(
      targetType: targetType,
      targetId: targetId,
      targetOwnerId: targetOwnerId,
      reason: reason,
    );
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Thanks for letting us know. We will review this report.'),
      ),
    );
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('Could not send report. ${_friendlyError(e, isVerified: isVerified)}')),
    );
  }
}

/// Asks for confirmation, then blocks [uid]. Returns true if blocked.
Future<bool> confirmAndBlockUser(
  BuildContext context,
  WidgetRef ref,
  String uid,
) async {
  // Blocking needs a verified email (Firestore rules). Unblocking does not.
  if (!ensureEmailVerified(context, ref, action: 'block users')) return false;
  final repo = ref.read(moderationRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);
  final isVerified = ref.read(isEmailVerifiedProvider);

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Block this user?'),
      content: const Text(
        'You will no longer see their listings, posts or messages, and you '
        'will not be able to message each other. You can unblock them any '
        'time from Profile > Blocked users.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Block'),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;

  try {
    await repo.blockUser(uid);
    messenger.showSnackBar(
      SnackBar(
        content: const Text('User blocked. Their content is now hidden.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => repo.unblockUser(uid).catchError((_) {}),
        ),
      ),
    );
    return true;
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('Could not block user. ${_friendlyError(e, isVerified: isVerified)}')),
    );
    return false;
  }
}

/// Unblocks [uid] and shows a SnackBar. Returns true on success.
Future<bool> unblockUserWithFeedback(
  BuildContext context,
  WidgetRef ref,
  String uid,
) async {
  final repo = ref.read(moderationRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await repo.unblockUser(uid);
    messenger.showSnackBar(const SnackBar(content: Text('User unblocked.')));
    return true;
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('Could not unblock user. ${_friendlyError(e)}')),
    );
    return false;
  }
}
