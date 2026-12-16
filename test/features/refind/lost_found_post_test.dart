import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vit_chennai_student_utility/features/refind/domain/entities/lost_found_post.dart';

void main() {
  group('LostFoundPost', () {
    final dateTime = DateTime(2026, 3, 14, 9);
    final createdAt = DateTime(2026, 3, 14, 10);

    LostFoundPost buildPost({String authorName = ''}) => LostFoundPost(
          id: 'post-1',
          authorId: 'user-42',
          authorName: authorName,
          type: PostType.found,
          title: 'Blue bottle',
          description: 'Found at the food court',
          category: ItemCategory.accessories,
          tags: const ['bottle', 'blue'],
          locationText: 'Food Court',
          geo: const GeoPoint(12.84, 80.15),
          imageUrls: const ['https://example.com/a.jpg', '/data/local.jpg'],
          status: PostStatus.open,
          dateTime: dateTime,
          createdAt: createdAt,
        );

    test('toMap stores the author name', () {
      final map = buildPost(authorName: 'Asha Rao').toMap();

      expect(map['authorId'], 'user-42');
      expect(map['authorName'], 'Asha Rao');
      expect(map['type'], 'found');
      expect(map['status'], 'open');
    });

    test('round-trips through toMap/fromMap with an author name', () {
      final original = buildPost(authorName: 'Asha Rao');

      final restored = LostFoundPost.fromMap(original.toMap(), original.id);

      expect(restored.id, original.id);
      expect(restored.authorId, original.authorId);
      expect(restored.authorName, 'Asha Rao');
      expect(restored.authorDisplayName, 'Asha Rao');
      expect(restored.type, original.type);
      expect(restored.title, original.title);
      expect(restored.category, original.category);
      expect(restored.tags, original.tags);
      expect(restored.locationText, original.locationText);
      expect(restored.geo, original.geo);
      expect(restored.status, original.status);
      expect(restored.dateTime, original.dateTime);
      expect(restored.createdAt, original.createdAt);
      expect(restored.remoteImageUrls, ['https://example.com/a.jpg']);
    });

    test('older posts without authorName read as Student', () {
      final map = buildPost().toMap()..remove('authorName');

      final restored = LostFoundPost.fromMap(map, 'doc-id');

      expect(restored.id, 'doc-id');
      expect(restored.authorName, '');
      expect(restored.authorDisplayName, 'Student');
    });

    test('copyWith keeps the author name', () {
      final copy = buildPost(authorName: 'Asha')
          .copyWith(status: PostStatus.resolved, imageUrls: const []);

      expect(copy.authorName, 'Asha');
      expect(copy.status, PostStatus.resolved);
      expect(copy.imageUrls, isEmpty);
    });
  });
}
