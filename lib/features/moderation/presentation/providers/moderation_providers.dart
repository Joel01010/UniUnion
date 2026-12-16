import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/moderation_repository.dart';
import '../../domain/report_target_type.dart';

final moderationRepositoryProvider = Provider<ModerationRepository>((ref) {
  final auth = ref.watch(authServiceProvider);
  return ModerationRepository(
    FirebaseFirestore.instance,
    () => auth.currentUser?.uid,
  );
});

/// uid of the signed-in user (null when signed out). Streams below re-subscribe
/// when it changes.
final _currentUidProvider = Provider<String?>((ref) {
  return ref.watch(authStateProvider.select((s) => s.asData?.value?.uid));
});

/// Users blocked by the signed-in user, newest first.
final blockedUsersProvider = StreamProvider<List<BlockedUser>>((ref) {
  final uid = ref.watch(_currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref.watch(moderationRepositoryProvider).watchBlockedUsers();
});

/// uids blocked by the signed-in user.
final blockedUserIdsProvider = StreamProvider<Set<String>>((ref) {
  final uid = ref.watch(_currentUidProvider);
  if (uid == null) return Stream.value(const <String>{});
  return ref.watch(moderationRepositoryProvider).watchBlockedUserIds();
});

/// Convenience for feeds: the blocked set, or empty while loading / on error,
/// so filtering never blocks rendering.
final blockedUserIdSetProvider = Provider<Set<String>>((ref) {
  return ref.watch(blockedUserIdsProvider).asData?.value ?? const <String>{};
});
