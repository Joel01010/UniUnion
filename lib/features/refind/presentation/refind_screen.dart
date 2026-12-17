import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../data/repositories/refind_repository.dart';
import '../domain/entities/lost_found_post.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import 'refind_ai_service.dart';
import '../../moderation/domain/report_target_type.dart';
import '../../moderation/presentation/providers/moderation_providers.dart';
import '../../moderation/presentation/widgets/content_actions_menu.dart';
import '../../chat/domain/entities/chat_room.dart';
import '../../chat/presentation/start_chat.dart';

class ReFindScreen extends ConsumerStatefulWidget {
  const ReFindScreen({super.key});

  @override
  ConsumerState<ReFindScreen> createState() => _ReFindScreenState();
}

class _ReFindScreenState extends ConsumerState<ReFindScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
  
  Future<void> _handleReFindAI() async {
    // 1. Pick Image
    // Compressed and resized to keep Storage uploads small (rules cap 5 MB).
    final XFile? photo = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 70,
      maxWidth: 1600,
    );
    if (photo == null) return;
    
    // 2. Show Loading
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Analyzing image with ReFind AI...')),
    );
    
    try {
        // 3. Process
        final service = ref.read(reFindAIServiceProvider);
        final result = await service.processImage(File(photo.path));
        
        // 4. Navigate to Create with Draft Data
        if (!mounted) return;
        context.push('/refind/create', extra: {
            'imagePath': photo.path,
            'aiDraft': result,
            'type': PostType.found, // Usually photos are for found items
        });
    } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
           const SnackBar(
             content: Text("Couldn't analyze the photo. You can still fill in the report yourself."),
           ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final postsAsync = ref.watch(reFindFeedProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('ReFind Lost & Found'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Lost Items'),
            Tab(text: 'Found Items'),
          ],
        ),
      ),
      body: postsAsync.when(
        data: (allPosts) {
          // Hide posts from blocked users.
          final blocked = ref.watch(blockedUserIdSetProvider);
          final posts = allPosts.where((p) => !blocked.contains(p.authorId)).toList();
          final lostPosts = posts.where((p) => p.type == PostType.lost).toList();
          final foundPosts = posts.where((p) => p.type == PostType.found).toList();

          return TabBarView(
            controller: _tabController,
            children: [
              _buildList(lostPosts, 'No lost items reported.'),
              _buildList(foundPosts, 'No found items reported.'),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Could not load posts. Check your connection and try again.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.extended(
            heroTag: 'ai_scan',
            onPressed: _handleReFindAI,
            icon: const Icon(Icons.camera_alt),
            label: const Text('AI Scan'),
            backgroundColor: Theme.of(context).primaryColor,
            foregroundColor: Colors.white,
            // The theme makes FABs circles, which crops this wide one's label.
            shape: const StadiumBorder(),
          ),
          const SizedBox(height: 16),
          FloatingActionButton(
            heroTag: 'manual_add',
            onPressed: () {
                context.push('/refind/create');
            },
            child: const Icon(Icons.edit),
          ),
        ],
      ),
    );
  }

  Future<void> _showDetails(LostFoundPost post) async {
    final wantsChat = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _PostDetailsSheet(post: post),
    );
    if (wantsChat != true || !mounted) return;
    await openChatWithOwner(
      context,
      ref,
      ownerUid: post.authorId,
      ownerName: post.authorName,
      contextType: ChatContextType.lostFoundPost,
      contextId: post.id,
      title: post.title,
    );
  }

  Widget _buildList(List<LostFoundPost> posts, String emptyMsg) {
    if (posts.isEmpty) {
      return EmptyStateWidget(message: emptyMsg, icon: Icons.saved_search);
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: posts.length,
      separatorBuilder: (context, index) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final post = posts[index];
        return Card(
          child: ListTile(
            // remoteImageUrls skips old local file paths saved by earlier builds.
            leading: post.remoteImageUrls.isNotEmpty
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      post.remoteImageUrls.first,
                      width: 50,
                      height: 50,
                      cacheWidth: 150,
                      fit: BoxFit.cover,
                      loadingBuilder: (c, child, progress) => progress == null
                          ? child
                          : const SizedBox(
                              width: 50,
                              height: 50,
                              child: Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                ),
                              ),
                            ),
                      errorBuilder: (c, e, s) => const SizedBox(
                        width: 50,
                        height: 50,
                        child: Icon(Icons.broken_image),
                      ),
                    ),
                  )
                : const Icon(Icons.image_not_supported),
            title: Text(post.title),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (post.description.isNotEmpty)
                  Text(post.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                Text(
                  'Posted by ${post.authorDisplayName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            onTap: () => _showDetails(post),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (post.status == PostStatus.resolved)
                  const Chip(label: Text('Resolved', style: TextStyle(fontSize: 10))),
                ContentActionsMenu(
                  targetType: ReportTargetType.lostFoundPost,
                  targetId: post.id,
                  ownerId: post.authorId,
                  reportTitle: 'Report post',
                  onDelete: () => ref.read(reFindRepositoryProvider).deletePost(post),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Details of a lost-and-found post. Pops `true` when the user wants to
/// message its author.
class _PostDetailsSheet extends ConsumerWidget {
  final LostFoundPost post;

  const _PostDetailsSheet({required this.post});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    // A "lost" post is written by the owner; a "found" post by the finder.
    final messageLabel = post.type == PostType.lost ? 'Message owner' : 'Message finder';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(post.type == PostType.lost ? 'LOST' : 'FOUND',
                style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(post.title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              post.type == PostType.lost
                  ? 'Lost by ${post.authorDisplayName}'
                  : 'Found by ${post.authorDisplayName}',
              style: theme.textTheme.bodyMedium,
            ),
            if (post.status == PostStatus.resolved) ...[
              const SizedBox(height: 8),
              const Chip(label: Text('Resolved')),
            ],
            if (post.remoteImageUrls.isNotEmpty) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  post.remoteImageUrls.first,
                  height: 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (c, e, s) => const SizedBox.shrink(),
                ),
              ),
            ],
            if (post.locationText.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 18),
                  const SizedBox(width: 4),
                  Expanded(child: Text(post.locationText)),
                ],
              ),
            ],
            if (post.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(post.description),
            ],
            if (canMessageOwner(ref, post.authorId)) ...[
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: Text(messageLabel),
                  // The screen opens the chat once the sheet has closed.
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
