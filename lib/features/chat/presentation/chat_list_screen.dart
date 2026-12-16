import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vit_chennai_student_utility/features/auth/presentation/providers/auth_provider.dart';
import '../data/repositories/chat_repository.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../moderation/presentation/providers/moderation_providers.dart';

class ChatListScreen extends ConsumerWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authServiceProvider).currentUser;
    if (user == null) return const Scaffold(body: Center(child: Text('Please login')));

    final chatsAsync = ref.watch(myChatsProvider(user.uid));
    final blocked = ref.watch(blockedUserIdSetProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: chatsAsync.when(
        data: (allChats) {
          // Hide conversations with blocked users, and empty rooms someone
          // else opened but never wrote in.
          final chats = allChats
              .where((c) => !blocked.contains(c.otherParticipant(user.uid)))
              .where((c) => c.lastMessage.isNotEmpty || c.createdBy == user.uid)
              .toList();
          if (chats.isEmpty) {
            return const EmptyStateWidget(
              message: 'No messages yet',
              subMessage: 'Message an owner from a listing or a lost-and-found post.',
              icon: Icons.chat_bubble_outline
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: chats.length,
            separatorBuilder: (c, i) => const Divider(),
            itemBuilder: (context, index) {
              final chat = chats[index];
              final otherName = chat.otherParticipantName(user.uid);
              return ListTile(
                leading: CircleAvatar(child: Text(otherName.substring(0, 1).toUpperCase())),
                title: Text(otherName, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      chat.listingTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      chat.lastMessage.isEmpty ? 'No messages yet' : chat.lastMessage,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
                isThreeLine: true,
                trailing: chat.unreadCount > 0 
                  ? CircleAvatar(radius: 10, backgroundColor: Colors.red, child: Text(chat.unreadCount.toString(), style: const TextStyle(fontSize: 10, color: Colors.white)))
                  : null,
                onTap: () {
                  context.push('/chats/${chat.id}', extra: chat);
                },
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Could not load your messages. Check your connection and try again.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
