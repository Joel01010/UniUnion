import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vit_chennai_student_utility/features/chat/domain/entities/chat_room.dart';

void main() {
  final updatedAt = DateTime(2026, 5, 2, 18, 5, 59, 250);

  group('ChatRoom.fromMap', () {
    test('reads all fields and converts the Timestamp', () {
      final room = ChatRoom.fromMap({
        'participants': ['alice-uid', 'bob-uid'],
        'listingId': 'listing-7',
        'listingTitle': 'Scientific calculator',
        'lastMessage': 'Is it still available?',
        'updatedAt': Timestamp.fromDate(updatedAt),
        'unreadCount': 2,
      }, 'room-1');

      expect(room.id, 'room-1');
      expect(room.participants, ['alice-uid', 'bob-uid']);
      expect(room.listingId, 'listing-7');
      expect(room.listingTitle, 'Scientific calculator');
      expect(room.lastMessage, 'Is it still available?');
      expect(room.updatedAt, updatedAt);
      expect(room.unreadCount, 2);
    });

    test('applies defaults for missing optional fields', () {
      final room = ChatRoom.fromMap({
        'updatedAt': Timestamp.fromDate(updatedAt),
      }, 'room-2');

      expect(room.id, 'room-2');
      expect(room.participants, isEmpty);
      expect(room.listingId, '');
      expect(room.listingTitle, 'Listing');
      expect(room.lastMessage, '');
      expect(room.unreadCount, 0);
    });
  });

  group('ChatMessage', () {
    test('round-trips through toMap/fromMap', () {
      final original = ChatMessage(
        id: 'msg-1',
        senderId: 'alice-uid',
        text: 'See you at AB2',
        createdAt: updatedAt,
      );

      final map = original.toMap();
      expect(map['createdAt'], isA<Timestamp>());

      final restored = ChatMessage.fromMap(map, original.id);
      expect(restored.id, original.id);
      expect(restored.senderId, original.senderId);
      expect(restored.text, original.text);
      expect(restored.createdAt, original.createdAt);
    });
  });
}
