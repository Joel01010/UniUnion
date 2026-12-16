import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vit_chennai_student_utility/features/locator/domain/entities/class_post.dart';

void main() {
  group('ClassPost', () {
    final spottedAt = DateTime(2026, 3, 14, 10, 30, 15, 123);
    final freeUntil = DateTime(2026, 3, 14, 11, 45);
    final expiresAt = DateTime(2026, 3, 14, 12);

    ClassPost buildPost({DateTime? freeUntil, String? notes, String authorName = ''}) => ClassPost(
          id: 'post-1',
          authorId: 'user-42',
          authorName: authorName,
          block: 'AB1',
          roomNumber: '204',
          spottedAt: spottedAt,
          freeUntil: freeUntil,
          notes: notes,
          expiresAt: expiresAt,
          confirmationsCount: 3,
          reportsCount: 1,
        );

    test('toMap stores dates as Firestore Timestamps', () {
      final map = buildPost(freeUntil: freeUntil, notes: 'Projector on').toMap();

      expect(map['spottedAt'], isA<Timestamp>());
      expect(map['freeUntil'], isA<Timestamp>());
      expect(map['expiresAt'], isA<Timestamp>());
      expect(map['spottedAt'], Timestamp.fromDate(spottedAt));
      expect(map['block'], 'AB1');
      expect(map['roomNumber'], '204');
      expect(map['confirmationsCount'], 3);
      expect(map['reportsCount'], 1);
    });

    test('round-trips through toMap/fromMap with all fields set', () {
      final original = buildPost(freeUntil: freeUntil, notes: 'Projector on');

      final restored = ClassPost.fromMap(original.toMap(), original.id);

      expect(restored.id, original.id);
      expect(restored.authorId, original.authorId);
      expect(restored.block, original.block);
      expect(restored.roomNumber, original.roomNumber);
      expect(restored.spottedAt, original.spottedAt);
      expect(restored.freeUntil, original.freeUntil);
      expect(restored.notes, original.notes);
      expect(restored.expiresAt, original.expiresAt);
      expect(restored.confirmationsCount, original.confirmationsCount);
      expect(restored.reportsCount, original.reportsCount);
    });

    test('round-trips with optional fields null', () {
      final original = buildPost();

      final map = original.toMap();
      expect(map['freeUntil'], isNull);
      expect(map['notes'], isNull);

      final restored = ClassPost.fromMap(map, original.id);
      expect(restored.freeUntil, isNull);
      expect(restored.notes, isNull);
      expect(restored.spottedAt, original.spottedAt);
      expect(restored.expiresAt, original.expiresAt);
    });

    test('fromMap uses the document id and defaults for missing fields', () {
      final restored = ClassPost.fromMap({
        'spottedAt': Timestamp.fromDate(spottedAt),
        'expiresAt': Timestamp.fromDate(expiresAt),
      }, 'doc-id');

      expect(restored.id, 'doc-id');
      expect(restored.authorId, '');
      expect(restored.block, '');
      expect(restored.roomNumber, '');
      expect(restored.confirmationsCount, 0);
      expect(restored.reportsCount, 0);
      expect(restored.authorName, '');
      expect(restored.authorDisplayName, 'Student');
    });

    test('round-trips the author name', () {
      final original = buildPost(authorName: 'Asha Rao');

      final map = original.toMap();
      expect(map['authorName'], 'Asha Rao');

      final restored = ClassPost.fromMap(map, original.id);
      expect(restored.authorName, 'Asha Rao');
      expect(restored.authorDisplayName, 'Asha Rao');
    });

    test('older posts without authorName read as Student', () {
      final map = buildPost().toMap()..remove('authorName');

      expect(ClassPost.fromMap(map, 'doc-id').authorDisplayName, 'Student');
    });
  });
}
