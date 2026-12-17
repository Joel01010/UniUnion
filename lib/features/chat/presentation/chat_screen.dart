import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vit_chennai_student_utility/features/auth/presentation/providers/auth_provider.dart';
import 'package:vit_chennai_student_utility/features/auth/presentation/providers/email_verification_provider.dart';
import 'package:vit_chennai_student_utility/features/auth/presentation/require_verified_email.dart';
import '../../moderation/domain/report_target_type.dart';
import '../../moderation/presentation/providers/moderation_providers.dart';
import '../../moderation/presentation/widgets/content_actions_menu.dart';
import '../../moderation/presentation/widgets/moderation_actions.dart';
import '../data/repositories/chat_repository.dart';
import '../domain/entities/chat_room.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final String roomId;
  final ChatRoom? chatRoom; // Optional, useful for header info if passed

  const ChatScreen({super.key, required this.roomId, this.chatRoom});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _controller = TextEditingController();
  bool _sending = false;
  bool _nameChecked = false;

  @override
  void initState() {
    super.initState();
    // The user who started the chat may not have known our name; store it
    // the first time we open the room.
    ref.listenManual<AsyncValue<ChatRoom?>>(
      chatRoomProvider(widget.roomId),
      (_, next) => _maybeStoreMyName(next.asData?.value),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _maybeStoreMyName(ChatRoom? room) {
    if (_nameChecked || room == null) return;
    final user = ref.read(authServiceProvider).currentUser;
    if (user == null || !room.participants.contains(user.uid)) return;
    // Room updates need a verified email; try again on a later open.
    if (!ref.read(isEmailVerifiedProvider)) return;
    _nameChecked = true;
    final myName = user.displayName?.trim() ?? '';
    final stored = room.participantNames[user.uid]?.trim() ?? '';
    if (myName.isEmpty || stored == myName) return;
    ref
        .read(chatRepositoryProvider)
        .setMyName(room.id, user.uid, myName)
        .catchError((_) {}); // Best effort; the name is cosmetic.
  }

  Future<void> _sendMessage({required bool isBlocked}) async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending || isBlocked) return;
    if (text.length > maxChatMessageLength) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Messages can be at most $maxChatMessageLength characters.')));
      return;
    }

    final user = ref.read(authServiceProvider).currentUser;
    if (user == null) return;
    // The rules reject messages from unverified accounts; keep the text.
    if (!ensureEmailVerified(context, ref, action: 'send messages')) return;
    final isVerified = ref.read(isEmailVerifiedProvider);

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    _controller.clear();
    try {
      await ref.read(chatRepositoryProvider).sendMessage(widget.roomId, user.uid, text);
    } catch (e) {
      // Put the text back so it is not lost.
      if (mounted && _controller.text.isEmpty) _controller.text = text;
      final denied = e is FirebaseException && e.code == 'permission-denied';
      messenger.showSnackBar(SnackBar(
        content: Text(denied
            ? permissionDeniedMessage(
                isVerified: isVerified,
                fallback: 'You can\'t send messages in this conversation.')
            : 'Message not sent. Check your connection and try again.'),
      ));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authServiceProvider).currentUser;
    if (user == null) return const Scaffold(body: Center(child: Text('Please login')));

    final messagesAsync = ref.watch(chatMessagesProvider(widget.roomId));
    final room = ref.watch(chatRoomProvider(widget.roomId)).asData?.value ?? widget.chatRoom;
    final otherUid = room?.otherParticipant(user.uid) ?? '';
    final isBlocked =
        otherUid.isNotEmpty && ref.watch(blockedUserIdSetProvider).contains(otherUid);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: room == null
            ? const Text('Chat')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(room.otherParticipantName(user.uid),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    room.listingTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
        actions: [
          if (otherUid.isNotEmpty)
            ContentActionsMenu(
              targetType: ReportTargetType.chat,
              targetId: widget.roomId,
              ownerId: otherUid,
              reportTitle: 'Report conversation',
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: messagesAsync.when(
              data: (messages) {
                if (messages.isEmpty) {
                  return const Center(child: Text('No messages yet. Say hi!'));
                }

                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final isMe = msg.senderId == user.uid;
                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
                        ),
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isMe ? theme.primaryColor : Colors.grey[200],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          msg.text,
                          style: TextStyle(color: isMe ? Colors.white : Colors.black),
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Could not load this conversation. Check your connection and try again.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: isBlocked
                ? _BlockedBanner(
                    onUnblock: () => unblockUserWithFeedback(context, ref, otherUid),
                  )
                : Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            maxLength: maxChatMessageLength,
                            minLines: 1,
                            maxLines: 4,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(
                              hintText: 'Type a message...',
                              counterText: '',
                            ),
                            onSubmitted: (_) => _sendMessage(isBlocked: isBlocked),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.send),
                          tooltip: 'Send',
                          onPressed: _sending ? null : () => _sendMessage(isBlocked: isBlocked),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _BlockedBanner extends StatelessWidget {
  final VoidCallback onUnblock;

  const _BlockedBanner({required this.onUnblock});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.block, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'You blocked this user',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(onPressed: onUnblock, child: const Text('Unblock')),
        ],
      ),
    );
  }
}
