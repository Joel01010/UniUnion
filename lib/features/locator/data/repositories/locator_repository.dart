import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/class_post.dart';

class LocatorRepository {
  final FirebaseFirestore _firestore;

  LocatorRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> get _posts =>
      _firestore.collection('empty_class_posts');

  Future<void> createPost(ClassPost post) async {
    final docRef = _posts.doc(post.id.isEmpty ? null : post.id);
    await docRef.set(post.toMap());
  }

  Stream<List<ClassPost>> getLivePosts() {
    final now = DateTime.now();
    // Simple query - no composite index needed
    return _posts
        .where('expiresAt', isGreaterThan: Timestamp.fromDate(now))
        .snapshots()
        .map((snapshot) {
      final posts = snapshot.docs
          .map((doc) => ClassPost.fromMap(doc.data(), doc.id))
          .where((post) => post.expiresAt.isAfter(DateTime.now()))
          .toList();
      // Sort in memory
      posts.sort((a, b) => b.spottedAt.compareTo(a.spottedAt));
      return posts;
    });
  }

  Future<void> confirmEmpty(String postId) async {
    await _posts.doc(postId).update({
      'confirmationsCount': FieldValue.increment(1),
    });
  }
}

final locatorRepositoryProvider = Provider<LocatorRepository>((ref) {
  return LocatorRepository(FirebaseFirestore.instance);
});

final locatorFeedProvider = StreamProvider<List<ClassPost>>((ref) {
  return ref.watch(locatorRepositoryProvider).getLivePosts();
});
