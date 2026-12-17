import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/repositories/lending_repository.dart';
import '../domain/entities/listing.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../../chat/domain/entities/chat_room.dart';
import '../../chat/presentation/start_chat.dart';
import '../../moderation/domain/report_target_type.dart';
import '../../moderation/presentation/widgets/content_actions_menu.dart';
import 'package:vit_chennai_student_utility/features/auth/presentation/require_verified_email.dart';

class BorrowDetailsScreen extends ConsumerStatefulWidget {
  final Listing listing;

  const BorrowDetailsScreen({super.key, required this.listing});

  @override
  ConsumerState<BorrowDetailsScreen> createState() => _BorrowDetailsScreenState();
}

class _BorrowDetailsScreenState extends ConsumerState<BorrowDetailsScreen> {
  bool _busy = false;

  Future<void> _messageOwner() async {
    setState(() => _busy = true);
    final listing = widget.listing;
    await openChatWithOwner(
      context,
      ref,
      ownerUid: listing.ownerId,
      ownerName: listing.ownerName,
      contextType: ChatContextType.listing,
      contextId: listing.id,
      title: listing.title,
    );
    if (mounted) setState(() => _busy = false);
  }

  /// Owner only: close an active listing (item returned / no longer needed)
  /// or reopen a closed or paused one.
  Future<void> _toggleClosed() async {
    if (!ensureEmailVerified(context, ref, action: 'update your listings')) return;
    final listing = widget.listing;
    final close = listing.status == ListingStatus.active;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(lendingRepositoryProvider).updateStatus(
          listing.id, close ? ListingStatus.closed : ListingStatus.active);
      messenger.showSnackBar(SnackBar(
        content: Text(close ? 'Listing closed.' : 'Listing reopened.'),
      ));
      if (router.canPop()) router.pop();
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Could not update the listing. Please try again.'),
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const primaryRed = Color(0xFFEF2D2D);
    final listing = widget.listing;
    final myUid = ref.watch(authServiceProvider).currentUser?.uid;
    final isOwner = myUid != null && myUid == listing.ownerId;
    final canMessage = canMessageOwner(ref, listing.ownerId);
    final statusLabel = switch (listing.status) {
      ListingStatus.active => 'ACTIVE REQUEST',
      ListingStatus.paused => 'PAUSED',
      ListingStatus.closed => 'CLOSED',
    };

    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Listing Details',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        actions: [
          ContentActionsMenu(
            targetType: ReportTargetType.listing,
            targetId: listing.id,
            ownerId: listing.ownerId,
            icon: Icons.more_horiz,
            iconColor: Colors.black,
            reportTitle: 'Report listing',
            onBlocked: () {
              if (mounted) context.pop();
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Container(
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Status Badge
                Text(
                  statusLabel,
                  style: const TextStyle(
                    color: primaryRed,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 12),

                // Title
                Text(
                  listing.title,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 4),

                // Subtitle
                Text(
                  listing.description,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 16),

                // Category and due date
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    _InfoChip(
                      icon: Icons.inventory_2,
                      label: _categoryLabel(listing.category),
                      color: primaryRed,
                    ),
                    if (listing.dueDate != null)
                      _InfoChip(
                        icon: Icons.event,
                        label: 'Needed by ${_formatDate(listing.dueDate!)}',
                        color: Colors.grey.shade700,
                      ),
                  ],
                ),
                const SizedBox(height: 32),

                // Posted by
                const Text(
                  'Posted by',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                _ParticipantTile(
                  name: isOwner ? 'You' : listing.ownerDisplayName,
                  role: 'Posted on ${_formatDate(listing.createdAt)}',
                  avatarColor: Colors.orange,
                  trailing: canMessage
                      ? IconButton.filled(
                          tooltip: 'Message owner',
                          style: IconButton.styleFrom(
                            backgroundColor: primaryRed,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: _busy ? null : _messageOwner,
                          icon: const Icon(Icons.chat_bubble, size: 16),
                        )
                      : const SizedBox.shrink(),
                ),
                const SizedBox(height: 32),

                // Handover location: the pickup area the owner typed.
                if (listing.locationArea.trim().isNotEmpty) ...[
                  const Text(
                    'Handover location',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(Icons.location_on, color: primaryRed),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          listing.locationArea.trim(),
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: !isOwner && !canMessage
          ? null
          : Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(10),
                    blurRadius: 10,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              child: SafeArea(
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton.icon(
                    onPressed: _busy ? null : (isOwner ? _toggleClosed : _messageOwner),
                    icon: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : Icon(isOwner
                            ? (listing.status == ListingStatus.active
                                ? Icons.check_circle
                                : Icons.replay)
                            : Icons.chat_bubble),
                    label: Text(
                      isOwner
                          ? (listing.status == ListingStatus.active
                              ? 'Mark as returned / close listing'
                              : 'Reopen listing')
                          : 'Message owner',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryRed,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: primaryRed.withAlpha(150),
                      disabledForegroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  static String _formatDate(DateTime date) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.month - 1]} ${date.day}';
  }

  static String _categoryLabel(ListingCategory category) {
    final name = category.name;
    return name[0].toUpperCase() + name.substring(1);
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoChip({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _ParticipantTile extends StatelessWidget {
  final String name;
  final String role;
  final Color avatarColor;
  final Widget trailing;

  const _ParticipantTile({
    required this.name,
    required this.role,
    required this.avatarColor,
    required this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: avatarColor.withAlpha(50),
          child: Icon(Icons.person, color: avatarColor),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              Text(
                role,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
            ],
          ),
        ),
        trailing,
      ],
    );
  }
}
