import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/presentation/widgets/empty_state_widget.dart';
import 'providers/moderation_providers.dart';
import 'widgets/moderation_actions.dart';

/// Lists the users the current user has blocked, with an Unblock button.
///
/// Firestore rules only let a user read their own profile, so blocked users
/// are shown by their account id.
class BlockedUsersScreen extends ConsumerWidget {
  const BlockedUsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blockedAsync = ref.watch(blockedUsersProvider);
    final dateFormat = DateFormat.yMMMd();

    return Scaffold(
      appBar: AppBar(title: const Text('Blocked users')),
      body: blockedAsync.when(
        data: (users) {
          if (users.isEmpty) {
            return const EmptyStateWidget(
              message: 'No blocked users',
              subMessage:
                  'Block someone from the menu on their post or chat to hide their content.',
              icon: Icons.block,
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: users.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final user = users[index];
              final shortId = user.uid.length > 8
                  ? '${user.uid.substring(0, 8)}...'
                  : user.uid;
              return ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person_off_outlined)),
                title: Text('User $shortId'),
                subtitle: Text(
                  user.blockedAt != null
                      ? 'Blocked on ${dateFormat.format(user.blockedAt!)}'
                      : 'Blocked just now',
                ),
                trailing: OutlinedButton(
                  onPressed: () => unblockUserWithFeedback(context, ref, user.uid),
                  child: const Text('Unblock'),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => EmptyStateWidget(
          message: 'Could not load blocked users',
          subMessage: 'Check your connection and try again.',
          icon: Icons.error_outline,
          onRetry: () => ref.invalidate(blockedUsersProvider),
        ),
      ),
    );
  }
}
