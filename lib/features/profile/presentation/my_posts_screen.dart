import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vit_chennai_student_utility/features/auth/presentation/providers/auth_provider.dart';
import 'package:vit_chennai_student_utility/features/lending/domain/entities/listing.dart';
import 'package:vit_chennai_student_utility/features/refind/data/repositories/refind_repository.dart';
import 'package:vit_chennai_student_utility/features/refind/domain/entities/lost_found_post.dart';
import 'package:vit_chennai_student_utility/features/auth/presentation/require_verified_email.dart';

/// One of the signed-in user's posts, from `listings` or `lost_found_posts`.
class _MyPost {
  final String id;
  final String collection;
  final String title;
  final String kindLabel;
  final String status;
  final DateTime? createdAt;
  final Map<String, dynamic> data;

  const _MyPost({
    required this.id,
    required this.collection,
    required this.title,
    required this.kindLabel,
    required this.status,
    required this.createdAt,
    required this.data,
  });

  bool get isLostFound => collection == 'lost_found_posts';

  /// Whether the post is still shown as open in the feeds.
  bool get isOpen => status == 'active' || status == 'open';

  /// Status shown to the user, e.g. "Active", "Closed", "Resolved".
  String get statusLabel {
    if (status.isEmpty) return '';
    return status[0].toUpperCase() + status.substring(1);
  }

  static _MyPost fromDoc(
      String collection, QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    final type = data['type'] as String? ?? '';
    final created = data['createdAt'];
    final String kind;
    if (collection == 'listings') {
      kind = 'LendLink request';
    } else {
      kind = type == 'found' ? 'Found item' : 'Lost item';
    }
    final title = (data['title'] as String?)?.trim();
    return _MyPost(
      id: doc.id,
      collection: collection,
      title: (title == null || title.isEmpty) ? '(untitled)' : title,
      kindLabel: kind,
      status: data['status'] as String? ?? '',
      createdAt: created is Timestamp ? created.toDate() : null,
      data: data,
    );
  }
}

final _myListingsProvider =
    StreamProvider.autoDispose.family<List<_MyPost>, String>((ref, uid) {
  return FirebaseFirestore.instance
      .collection('listings')
      .where('ownerId', isEqualTo: uid)
      .snapshots()
      .map((s) => s.docs.map((d) => _MyPost.fromDoc('listings', d)).toList());
});

final _myLostFoundProvider =
    StreamProvider.autoDispose.family<List<_MyPost>, String>((ref, uid) {
  return FirebaseFirestore.instance
      .collection('lost_found_posts')
      .where('authorId', isEqualTo: uid)
      .snapshots()
      .map((s) =>
          s.docs.map((d) => _MyPost.fromDoc('lost_found_posts', d)).toList());
});

/// Lists the signed-in user's LendLink listings (open, paused and closed) and
/// ReFind posts. Tapping a listing opens its details, where the owner can
/// close or reopen it; tapping a ReFind post lets the owner mark it resolved
/// or open again. Every post can be deleted.
class MyPostsScreen extends ConsumerWidget {
  const MyPostsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authServiceProvider).currentUser?.uid;
    if (uid == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('My posts')),
        body: const Center(child: Text('Please sign in to see your posts.')),
      );
    }

    final listings = ref.watch(_myListingsProvider(uid));
    final lostFound = ref.watch(_myLostFoundProvider(uid));

    Widget body;
    if (listings.hasError || lostFound.hasError) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            "Couldn't load your posts. Check your connection and try again.",
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else if (!listings.hasValue || !lostFound.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      final posts = [...listings.requireValue, ...lostFound.requireValue]
        ..sort((a, b) {
          final at = a.createdAt, bt = b.createdAt;
          if (at == null || bt == null) return 0;
          return bt.compareTo(at);
        });
      body = posts.isEmpty
          ? const Center(child: Text("You haven't posted anything yet."))
          : ListView.separated(
              itemCount: posts.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) => _PostTile(post: posts[i]),
            );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('My posts')),
      body: body,
    );
  }
}

class _PostTile extends ConsumerStatefulWidget {
  final _MyPost post;
  const _PostTile({required this.post});

  @override
  ConsumerState<_PostTile> createState() => _PostTileState();
}

class _PostTileState extends ConsumerState<_PostTile> {
  bool _deleting = false;

  Future<void> _confirmAndDelete() async {
    final post = widget.post;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete post?'),
        content: Text(
          '"${post.title}" will be removed for everyone'
          '${post.isLostFound ? ', together with its photos' : ''}. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      if (post.isLostFound) {
        // Removes Storage files under lost_found/{uid}/{postId}/, then the doc.
        await ref
            .read(reFindRepositoryProvider)
            .deletePost(LostFoundPost.fromMap(post.data, post.id));
      } else {
        await FirebaseFirestore.instance
            .collection(post.collection)
            .doc(post.id)
            .delete();
      }
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Post deleted')));
      }
    } catch (_) {
      if (mounted) {
        setState(() => _deleting = false);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Couldn't delete the post. Please try again.")));
      }
    }
  }

  void _open() {
    final post = widget.post;
    if (post.isLostFound) {
      _showLostFoundActions();
      return;
    }
    final listing = Listing.fromMap(post.data, post.id);
    if (!listing.isSupported) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('This old request type is no longer supported. You can delete it.'),
      ));
      return;
    }
    context.push('/lending/details', extra: listing);
  }

  Future<void> _showLostFoundActions() async {
    if (!ensureEmailVerified(context, ref, action: 'update your posts')) return;
    final post = widget.post;
    final resolved = post.status == PostStatus.resolved.name;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(post.title, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('${post.kindLabel} · ${post.statusLabel}'),
            ),
            ListTile(
              leading: Icon(resolved ? Icons.replay : Icons.check_circle_outline),
              title: Text(resolved ? 'Mark as open again' : 'Mark as resolved'),
              subtitle: Text(resolved
                  ? 'Show it as open in ReFind again.'
                  : 'The item is back with its owner.'),
              onTap: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(reFindRepositoryProvider).setStatus(
          post.id, resolved ? PostStatus.open : PostStatus.resolved);
      messenger.showSnackBar(SnackBar(
        content: Text(resolved ? 'Post reopened.' : 'Post marked as resolved.'),
      ));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(
        content: Text('Could not update the post. Please try again.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final scheme = Theme.of(context).colorScheme;
    final isOpen = post.isOpen;
    return ListTile(
      onTap: _deleting ? null : _open,
      leading: Icon(post.isLostFound ? Icons.search : Icons.handshake_outlined),
      title: Text(post.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          children: [
            Flexible(child: Text(post.kindLabel)),
            const SizedBox(width: 8),
            if (post.status.isNotEmpty)
              Chip(
                label: Text(post.statusLabel),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                backgroundColor: isOpen
                    ? scheme.primaryContainer
                    : scheme.surfaceContainerHighest,
              ),
          ],
        ),
      ),
      trailing: _deleting
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              color: Colors.red,
              onPressed: _confirmAndDelete,
            ),
    );
  }
}
