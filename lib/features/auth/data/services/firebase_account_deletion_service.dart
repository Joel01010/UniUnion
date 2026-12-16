import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vit_chennai_student_utility/features/refind/data/repositories/refind_repository.dart';
import 'package:vit_chennai_student_utility/features/refind/domain/entities/lost_found_post.dart';
import '../../domain/repositories/account_deletion_service.dart';
import '../../domain/repositories/auth_service.dart';
import '../../presentation/providers/auth_provider.dart';

/// Deletes everything the signed-in user owns, then the Auth account.
///
/// Order: listings -> lost & found posts (+ Storage photos) -> empty-class
/// posts -> block list -> users/{uid} -> Firebase Auth user.
/// Every step is idempotent, so a failed run can simply be retried.
class FirebaseAccountDeletionService implements AccountDeletionService {
  final AuthService _auth;
  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;
  final ReFindRepository _reFindRepository;

  FirebaseAccountDeletionService(
    this._auth,
    this._firestore,
    this._storage,
    this._reFindRepository,
  );

  /// Firebase requires a sign-in within about the last 5 minutes for
  /// `User.delete()`. Re-authenticating before touching any data avoids
  /// ending up with deleted content but a surviving account.
  static const Duration _recentLoginWindow = Duration(minutes: 4);

  static const int _batchSize = 400;

  @override
  Future<void> deleteAccount({
    required PasswordPrompt passwordPrompt,
    void Function(String step)? onProgress,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Please sign in again to continue.');
    final uid = user.uid;

    if (_needsRecentLogin(user)) {
      onProgress?.call('Verifying your identity…');
      await _auth.reauthenticate(passwordPrompt: passwordPrompt);
    }

    onProgress?.call('Deleting your listings…');
    await _deleteQuery(
        _firestore.collection('listings').where('ownerId', isEqualTo: uid));

    onProgress?.call('Deleting your lost & found posts and photos…');
    await _deleteLostFoundPosts(uid);

    onProgress?.call('Deleting your empty-class posts…');
    await _deleteQuery(_firestore
        .collection('empty_class_posts')
        .where('authorId', isEqualTo: uid));

    onProgress?.call('Deleting your profile…');
    final userDoc = _firestore.collection('users').doc(uid);
    await _deleteQuery(userDoc.collection('blocked'));
    await userDoc.delete();

    onProgress?.call('Deleting your account…');
    try {
      await _auth.deleteCurrentUser();
    } on RecentLoginRequiredException {
      onProgress?.call('Verifying your identity…');
      await _auth.reauthenticate(passwordPrompt: passwordPrompt);
      onProgress?.call('Deleting your account…');
      await _auth.deleteCurrentUser();
    }
    // authStateChanges now emits null and the router redirects to /login.
  }

  bool _needsRecentLogin(User user) {
    try {
      final last = user.metadata.lastSignInTime;
      if (last == null) return true;
      return DateTime.now().difference(last) > _recentLoginWindow;
    } catch (_) {
      return false; // e.g. mock users without metadata
    }
  }

  Future<void> _deleteLostFoundPosts(String uid) async {
    final snapshot = await _firestore
        .collection('lost_found_posts')
        .where('authorId', isEqualTo: uid)
        .get();
    for (final doc in snapshot.docs) {
      LostFoundPost post;
      try {
        post = LostFoundPost.fromMap(doc.data(), doc.id);
      } catch (_) {
        // Malformed doc: still remove its photo folder and the doc itself.
        await _deleteFolder(_storage.ref('lost_found/$uid/${doc.id}'));
        await doc.reference.delete();
        continue;
      }
      // Removes lost_found/{uid}/{postId}/* from Storage, then the doc.
      await _reFindRepository.deletePost(post);
    }

    // Best effort: photo folders left behind by interrupted posts. Listing
    // lost_found/{uid}/ needs a Storage rule that allows it; if it is not
    // allowed, only the per-post folders above are cleaned.
    try {
      final root = await _storage.ref('lost_found/$uid').listAll();
      for (final prefix in root.prefixes) {
        await _deleteFolder(prefix);
      }
      for (final item in root.items) {
        await _deleteRef(item);
      }
    } on FirebaseException catch (e) {
      debugPrint('Skipping orphaned photo cleanup: ${e.code}');
    }
  }

  /// Deletes every file under [folder], recursively. Missing files are ignored.
  Future<void> _deleteFolder(Reference folder) async {
    final ListResult result;
    try {
      result = await folder.listAll();
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') return;
      rethrow;
    }
    for (final item in result.items) {
      await _deleteRef(item);
    }
    for (final prefix in result.prefixes) {
      await _deleteFolder(prefix);
    }
  }

  Future<void> _deleteRef(Reference ref) async {
    try {
      await ref.delete();
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') rethrow;
    }
  }

  /// Deletes all docs matching [query] in batches.
  Future<void> _deleteQuery(Query<Map<String, dynamic>> query) async {
    while (true) {
      final snapshot = await query.limit(_batchSize).get();
      if (snapshot.docs.isEmpty) return;
      final batch = _firestore.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      if (snapshot.docs.length < _batchSize) return;
    }
  }
}

final accountDeletionServiceProvider = Provider<AccountDeletionService>((ref) {
  return FirebaseAccountDeletionService(
    ref.watch(authServiceProvider),
    FirebaseFirestore.instance,
    FirebaseStorage.instance,
    ref.watch(reFindRepositoryProvider),
  );
});
