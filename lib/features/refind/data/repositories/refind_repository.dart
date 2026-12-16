import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../domain/entities/lost_found_post.dart';

const bool useMockData = false;

/// Matches the size limit in firebase/storage.rules.
const int maxPostImageBytes = 5 * 1024 * 1024;

/// A photo upload failed. [message] is safe to show to the user.
class ReFindUploadException implements Exception {
  final String message;
  final Object? cause;

  const ReFindUploadException(this.message, [this.cause]);

  @override
  String toString() => message;
}

class ReFindRepository {
  final FirebaseFirestore? _firestore;
  final FirebaseStorage? _storage;

  ReFindRepository(this._firestore, [this._storage]);

  static const String _collection = 'lost_found_posts';
  static const String _storageRoot = 'lost_found';

  /// A fresh post id. Generate it before uploading so the Storage folder
  /// (`lost_found/{uid}/{postId}/`) and the Firestore doc id match.
  String newPostId() {
    if (useMockData) return const Uuid().v4();
    return _firestore!.collection(_collection).doc().id;
  }

  Future<void> createPost(LostFoundPost post) async {
    if (useMockData) return;
    final docRef = _firestore!.collection(_collection).doc(post.id.isEmpty ? null : post.id);
    await docRef.set(post.toMap());
  }

  /// Uploads [images] to `lost_found/{authorId}/{post.id}/`, then creates the
  /// post with their download URLs in `imageUrls`.
  ///
  /// If an upload fails, no Firestore doc is created and a
  /// [ReFindUploadException] is thrown. If the Firestore write fails after the
  /// uploads, the uploaded files are removed again.
  /// [onProgress] gets the overall upload fraction, 0.0 to 1.0.
  Future<void> createPostWithImages(
    LostFoundPost post,
    List<File> images, {
    void Function(double progress)? onProgress,
  }) async {
    if (post.id.isEmpty) {
      throw ArgumentError('post.id must be set before uploading images');
    }
    if (useMockData) {
      onProgress?.call(1);
      return;
    }

    final uploaded = <Reference>[];
    final urls = <String>[];
    try {
      for (var i = 0; i < images.length; i++) {
        final ref = await _uploadImage(
          uid: post.authorId,
          postId: post.id,
          file: images[i],
          onProgress: onProgress == null
              ? null
              : (p) => onProgress((i + p) / images.length),
        );
        uploaded.add(ref);
        urls.add(await ref.getDownloadURL());
      }
    } catch (e) {
      await _deleteRefs(uploaded);
      if (e is ReFindUploadException) rethrow;
      throw ReFindUploadException(_uploadErrorMessage(e), e);
    }
    onProgress?.call(1);

    try {
      await createPost(post.copyWith(imageUrls: urls));
    } catch (_) {
      await _deleteRefs(uploaded);
      rethrow;
    }
  }

  Future<Reference> _uploadImage({
    required String uid,
    required String postId,
    required File file,
    void Function(double progress)? onProgress,
  }) async {
    final size = await file.length();
    if (size >= maxPostImageBytes) {
      throw const ReFindUploadException(
          'This photo is too large (max 5 MB). Please choose a smaller one.');
    }

    final ext = file.path.split('.').last.toLowerCase();
    final contentType = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'heic' => 'image/heic',
      _ => 'image/jpeg',
    };
    final fileExt = contentType == 'image/jpeg' ? 'jpg' : ext;

    final ref = _storage!
        .ref()
        .child('$_storageRoot/$uid/$postId/${const Uuid().v4()}.$fileExt');
    final task = ref.putFile(file, SettableMetadata(contentType: contentType));

    final sub = onProgress == null
        ? null
        : task.snapshotEvents.listen((s) {
            if (s.totalBytes > 0) onProgress(s.bytesTransferred / s.totalBytes);
          }, onError: (_) {});
    try {
      await task;
    } finally {
      await sub?.cancel();
    }
    return ref;
  }

  String _uploadErrorMessage(Object e) {
    if (e is FirebaseException) {
      switch (e.code) {
        case 'unauthorized':
        case 'unauthenticated':
          return "You don't have permission to upload photos. Please sign in again with your VIT student account.";
        case 'retry-limit-exceeded':
        case 'network-request-failed':
          return 'Network problem while uploading the photo. Check your connection and try again.';
        case 'quota-exceeded':
          return 'Photo uploads are temporarily unavailable. Please try again later.';
        case 'canceled':
          return 'Photo upload was cancelled.';
      }
    }
    if (e is FileSystemException) {
      return "Couldn't read the photo from your phone. Please take or pick it again.";
    }
    return "Couldn't upload the photo. Check your connection and try again.";
  }

  Stream<List<LostFoundPost>> getPosts() {
    if (useMockData) {
      return Stream.value(_getMockPosts());
    }
    return _firestore!.collection(_collection)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => LostFoundPost.fromMap(doc.data(), doc.id)).toList();
    });
  }
  
  Future<void> resolvePost(String id) async {
    if (useMockData) return;
    await _firestore!.collection(_collection).doc(id).update({
      'status': PostStatus.resolved.name,
    });
  }

  /// Deletes the post's photos from Storage, then the Firestore doc.
  /// Missing files are ignored.
  Future<void> deletePost(LostFoundPost post) async {
    if (useMockData) return;
    await _deletePostImages(post);
    await _firestore!.collection(_collection).doc(post.id).delete();
  }

  Future<void> _deletePostImages(LostFoundPost post) async {
    final storage = _storage!;
    final refs = <String, Reference>{};

    // Files named in the post (only real download URLs; old posts may hold
    // local paths from the poster's phone).
    for (final url in post.imageUrls) {
      if (!url.startsWith('http')) continue;
      try {
        final ref = storage.refFromURL(url);
        refs[ref.fullPath] = ref;
      } catch (_) {
        // Not a Firebase Storage URL; nothing to delete.
      }
    }

    // Anything else left in the post's folder (e.g. from an interrupted post).
    if (post.authorId.isNotEmpty && post.id.isNotEmpty) {
      try {
        final list = await storage
            .ref()
            .child('$_storageRoot/${post.authorId}/${post.id}')
            .listAll();
        for (final item in list.items) {
          refs[item.fullPath] = item;
        }
      } on FirebaseException catch (e) {
        if (e.code != 'object-not-found') rethrow;
      }
    }

    for (final ref in refs.values) {
      try {
        await ref.delete();
      } on FirebaseException catch (e) {
        if (e.code != 'object-not-found') rethrow;
      }
    }
  }

  /// Best-effort cleanup; errors are swallowed.
  Future<void> _deleteRefs(List<Reference> refs) async {
    for (final ref in refs) {
      try {
        await ref.delete();
      } catch (_) {}
    }
  }

  List<LostFoundPost> _getMockPosts() {
    final now = DateTime.now();
    return [
      LostFoundPost(
        id: 'lf1',
        authorId: 'user1',
        type: PostType.lost,
        title: 'Lost Blue Umbrella',
        description: 'Left it in A301 after morning class.',
        category: ItemCategory.accessories,
        tags: ['umbrella', 'blue', 'A block'],
        locationText: 'A Block, 3rd Floor',
        status: PostStatus.open,
        dateTime: now.subtract(const Duration(hours: 3)),
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
      LostFoundPost(
        id: 'lf2',
        authorId: 'user2',
        type: PostType.found,
        title: 'Found Student ID Card',
        description: 'Found near Main Canteen. Name: Rahul Sharma',
        category: ItemCategory.idCards,
        tags: ['id card', 'student'],
        locationText: 'Main Canteen',
        status: PostStatus.open,
        dateTime: now.subtract(const Duration(hours: 1)),
        createdAt: now.subtract(const Duration(hours: 1)),
      ),
      LostFoundPost(
        id: 'lf3',
        authorId: 'user3',
        type: PostType.lost,
        title: 'Lost AirPods Pro Case',
        description: 'White case, might be in Library or B Block.',
        category: ItemCategory.electronics,
        tags: ['airpods', 'electronics', 'apple'],
        locationText: 'Library / B Block',
        status: PostStatus.open,
        dateTime: now.subtract(const Duration(minutes: 30)),
        createdAt: now.subtract(const Duration(minutes: 30)),
      ),
    ];
  }
}

final reFindRepositoryProvider = Provider<ReFindRepository>((ref) {
  return ReFindRepository(
    useMockData ? null : FirebaseFirestore.instance,
    useMockData ? null : FirebaseStorage.instance,
  );
});

final reFindFeedProvider = StreamProvider<List<LostFoundPost>>((ref) {
  return ref.watch(reFindRepositoryProvider).getPosts();
});
