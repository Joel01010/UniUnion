import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/report_target_type.dart';
import '../providers/moderation_providers.dart';
import 'moderation_actions.dart';

enum _ContentAction { report, block, unblock, delete }

/// Overflow menu for user-generated content: "Report" and "Block user".
///
/// Hidden on the current user's own content, unless [onDelete] is given, in
/// which case the owner gets a "Delete" item (with confirmation) instead.
class ContentActionsMenu extends ConsumerWidget {
  final ReportTargetType targetType;
  final String targetId;

  /// uid of the user who created the content (or the other chat participant).
  final String ownerId;

  final Color? iconColor;
  final IconData icon;
  final String reportTitle;

  /// Called after the owner was blocked (e.g. to close a details screen).
  final VoidCallback? onBlocked;

  /// Shown to the owner only. Called after the user confirms.
  final Future<void> Function()? onDelete;
  final String deleteConfirmMessage;

  const ContentActionsMenu({
    super.key,
    required this.targetType,
    required this.targetId,
    required this.ownerId,
    this.iconColor,
    this.icon = Icons.more_vert,
    this.reportTitle = 'Report content',
    this.onBlocked,
    this.onDelete,
    this.deleteConfirmMessage = 'This post will be permanently removed.',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final myUid = ref.watch(authServiceProvider).currentUser?.uid;
    final isOwn = myUid != null && myUid == ownerId;
    if (isOwn && onDelete == null) return const SizedBox.shrink();

    final isBlocked = ref.watch(blockedUserIdSetProvider).contains(ownerId);
    final canBlock = !isOwn && myUid != null && ownerId.isNotEmpty;

    return PopupMenuButton<_ContentAction>(
      icon: Icon(icon, color: iconColor),
      tooltip: 'More options',
      onSelected: (action) => _onSelected(context, ref, action),
      itemBuilder: (context) => [
        if (isOwn)
          _item(context, _ContentAction.delete, Icons.delete_outline, 'Delete',
              destructive: true)
        else ...[
          _item(context, _ContentAction.report, Icons.flag_outlined, 'Report'),
          if (canBlock && !isBlocked)
            _item(context, _ContentAction.block, Icons.block, 'Block user',
                destructive: true),
          if (canBlock && isBlocked)
            _item(context, _ContentAction.unblock, Icons.lock_open,
                'Unblock user'),
        ],
      ],
    );
  }

  PopupMenuItem<_ContentAction> _item(
    BuildContext context,
    _ContentAction value,
    IconData icon,
    String label, {
    bool destructive = false,
  }) {
    final color = destructive ? Theme.of(context).colorScheme.error : null;
    return PopupMenuItem<_ContentAction>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Text(label, style: TextStyle(color: color)),
        ],
      ),
    );
  }

  Future<void> _onSelected(
    BuildContext context,
    WidgetRef ref,
    _ContentAction action,
  ) async {
    switch (action) {
      case _ContentAction.report:
        await reportContentFlow(
          context,
          ref,
          targetType: targetType,
          targetId: targetId,
          targetOwnerId: ownerId,
          title: reportTitle,
        );
      case _ContentAction.block:
        final blocked = await confirmAndBlockUser(context, ref, ownerId);
        if (blocked) onBlocked?.call();
      case _ContentAction.unblock:
        await unblockUserWithFeedback(context, ref, ownerId);
      case _ContentAction.delete:
        await _confirmDelete(context);
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final delete = onDelete;
    if (delete == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete post?'),
        content: Text(deleteConfirmMessage),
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await delete();
      messenger.showSnackBar(const SnackBar(content: Text('Post deleted.')));
    } catch (e) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not delete post. Please try again.')),
      );
    }
  }
}
