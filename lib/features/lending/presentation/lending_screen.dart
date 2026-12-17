import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/repositories/lending_repository.dart';
import '../domain/entities/listing.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../../moderation/domain/report_target_type.dart';
import '../../moderation/presentation/providers/moderation_providers.dart';
import '../../moderation/presentation/widgets/content_actions_menu.dart';

class LendingScreen extends ConsumerStatefulWidget {
  const LendingScreen({super.key});

  @override
  ConsumerState<LendingScreen> createState() => _LendingScreenState();
}

class _LendingScreenState extends ConsumerState<LendingScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _matchesQuery(Listing l) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return l.title.toLowerCase().contains(q) ||
        l.description.toLowerCase().contains(q) ||
        l.locationArea.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final listingsAsync = ref.watch(listingsFeedProvider);
    final blocked = ref.watch(blockedUserIdSetProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F5),
      body: SafeArea(
        child: Column(
          children: [
            // Custom Header (Location + Profile)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Row(
                children: [
                  const Icon(Icons.location_on, color: Color(0xFFEF2D2D)),
                  const SizedBox(width: 8),
                  Text(
                    'VIT Chennai',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => context.go('/profile'),
                    child: const _MyAvatar(),
                  ),
                ],
              ),
            ),
            
            // Search
            Padding(
              padding: const EdgeInsets.all(20),
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Search for items...',
                  prefixIcon: const Icon(Icons.search, color: Colors.grey),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close, color: Colors.grey),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                ),
              ),
            ),

            // Feed
            Expanded(
              child: listingsAsync.when(
                data: (listings) {
                  final filteredListings = listings.where((l) {
                    if (!l.isSupported) return false; // legacy cash requests
                    if (l.status != ListingStatus.active) return false; // closed or paused
                    if (blocked.contains(l.ownerId)) return false;
                    return _matchesQuery(l);
                  }).toList();

                  if (filteredListings.isEmpty && _query.trim().isNotEmpty) {
                    return const EmptyStateWidget(
                      message: 'No matching requests',
                      subMessage: 'Try a different search.',
                      icon: Icons.search_off,
                    );
                  }
                  if (filteredListings.isEmpty) {
                    return const EmptyStateWidget(
                      message: 'No active requests',
                      subMessage: 'Check back later or post a request!',
                      icon: Icons.inventory_2_outlined,
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                    itemCount: filteredListings.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 20),
                    itemBuilder: (context, index) {
                      final listing = filteredListings[index];
                      return _ListingCard(listing: listing);
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, stack) => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Could not load requests. Check your connection and try again.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        // Each tab stays alive in the shell, so FAB hero tags must differ.
        heroTag: 'lending_add',
        onPressed: () => context.push('/lending/create'),
        backgroundColor: const Color(0xFFEF2D2D),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }
}

/// The signed-in user's Google photo, or their initial.
class _MyAvatar extends ConsumerWidget {
  const _MyAvatar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authServiceProvider).currentUser;
    final photoUrl = user?.photoURL;
    final name = (user?.displayName?.trim().isNotEmpty ?? false)
        ? user!.displayName!.trim()
        : (user?.email ?? '');
    final initial = name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();
    return Semantics(
      label: 'Profile',
      button: true,
      child: CircleAvatar(
        backgroundColor: const Color(0xFFEF2D2D).withValues(alpha: 0.15),
        foregroundImage: photoUrl != null && photoUrl.isNotEmpty
            ? NetworkImage(photoUrl)
            : null,
        child: Text(
          initial,
          style: const TextStyle(
            color: Color(0xFFEF2D2D),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

class _ListingCard extends StatelessWidget {
  final Listing listing;

  const _ListingCard({required this.listing});

  /// "5m ago", "3h ago", "2d ago", or '' if the date is unknown.
  static String _timeAgo(DateTime date) {
    if (date.year < 2000) return '';
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final postedAgo = _timeAgo(listing.createdAt);
    final postedBy = postedAgo.isEmpty
        ? 'Posted by ${listing.ownerDisplayName}'
        : 'Posted by ${listing.ownerDisplayName} · $postedAgo';

    return Container(
      constraints: const BoxConstraints(minHeight: 200),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2C3E50), Color(0xFF000000)],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => context.push('/lending/details', extra: listing),
          child: Stack(
            children: [
              // Report / block menu
              Positioned(
                top: 4,
                right: 4,
                child: ContentActionsMenu(
                  targetType: ReportTargetType.listing,
                  targetId: listing.id,
                  ownerId: listing.ownerId,
                  iconColor: Colors.white,
                  reportTitle: 'Report listing',
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        listing.category == ListingCategory.other
                            ? 'ESSENTIALS'
                            : listing.category.name.toUpperCase(),
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 40),

                    // Title
                    Text(
                      listing.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (listing.locationArea.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, color: Colors.white70, size: 16),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              listing.locationArea,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Footer: who posted it + open details
                    Row(
                      children: [
                        const Icon(Icons.person_outline, color: Colors.white70, size: 16),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            postedBy,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF2D2D),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'View',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                              SizedBox(width: 4),
                              Icon(Icons.chevron_right, color: Colors.white, size: 18),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
