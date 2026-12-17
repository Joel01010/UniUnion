import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../../auth/presentation/providers/email_verification_provider.dart';
import '../../auth/presentation/require_verified_email.dart';
import '../../moderation/presentation/providers/moderation_providers.dart';
import '../data/repositories/chat_repository.dart';

/// Whether the signed-in user may start a chat with [ownerUid]: not their own
/// post, and an owner they have not blocked.
bool canMessageOwner(WidgetRef ref, String ownerUid) {
  final myUid = ref.watch(authServiceProvider).currentUser?.uid;
  if (myUid == null || ownerUid.isEmpty || ownerUid == myUid) return false;
  return !ref.watch(blockedUserIdSetProvider).contains(ownerUid);
}

/// Opens (or creates) the chat with [ownerUid] about a post and pushes the
/// chat screen. Shows a SnackBar if that is not possible.
Future<void> openChatWithOwner(
  BuildContext context,
  WidgetRef ref, {
  required String ownerUid,
  String? ownerName,
  required String contextType,
  required String contextId,
  required String title,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  final user = ref.read(authServiceProvider).currentUser;
  if (user == null) {
    messenger.showSnackBar(
        const SnackBar(content: Text('Please sign in to send messages.')));
    return;
  }
  if (ownerUid.isEmpty || ownerUid == user.uid) return;
  if (ref.read(blockedUserIdSetProvider).contains(ownerUid)) {
    messenger.showSnackBar(const SnackBar(
        content: Text('You blocked this user. Unblock them to send a message.')));
    return;
  }
  // Starting a chat writes a room; the rules require a verified email.
  if (!ensureEmailVerified(context, ref, action: 'send messages')) return;
  final isVerified = ref.read(isEmailVerifiedProvider);

  try {
    final room = await ref.read(chatRepositoryProvider).getOrCreateRoom(
          myUid: user.uid,
          myName: user.displayName,
          otherUid: ownerUid,
          otherName: ownerName,
          contextType: contextType,
          contextId: contextId,
          title: title,
        );
    router.push('/chats/${room.id}', extra: room);
  } on FirebaseException catch (e) {
    messenger.showSnackBar(SnackBar(
      content: Text(e.code == 'permission-denied'
          ? permissionDeniedMessage(
              isVerified: isVerified,
              fallback: 'You can\'t message this user about this post.')
          : 'Could not open the chat. Check your connection and try again.'),
    ));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(
        content: Text('Could not open the chat. Please try again.')));
  }
}
