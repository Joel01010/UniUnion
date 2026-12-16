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
      // Older rooms only have listingId; it becomes the context id.
      expect(room.contextId, 'listing-7');
      expect(room.contextType, ChatContextType.listing);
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
      expect(room.contextId, '');
      expect(room.contextType, ChatContextType.listing);
      expect(room.participantNames, isEmpty);
      expect(room.createdBy, '');
      expect(room.listingTitle, 'Listing');
      expect(room.lastMessage, '');
      expect(room.unreadCount, 0);
    });
  });

  group('ChatRoom (current format)', () {
    final room = ChatRoom.fromMap({
      'participants': ['alice-uid', 'bob-uid'],
      'participantNames': {'alice-uid': 'Alice', 'bob-uid': '  '},
      'contextType': ChatContextType.lostFoundPost,
      'contextId': 'post-3',
      'listingTitle': 'Blue umbrella',
      'lastMessage': '',
      'createdBy': 'alice-uid',
      'createdAt': null, // pending server timestamp
      'updatedAt': null,
    }, 'room-3');

    test('reads context and names', () {
      expect(room.contextType, ChatContextType.lostFoundPost);
      expect(room.contextId, 'post-3');
      expect(room.createdBy, 'alice-uid');
      expect(room.otherParticipantName('bob-uid'), 'Alice');
    });

    test('falls back to Student for blank or missing names', () {
      expect(room.otherParticipantName('alice-uid'), fallbackParticipantName);
      expect(room.nameOf('someone-else'), fallbackParticipantName);
    });

    test('tolerates pending timestamps', () {
      expect(room.updatedAt, isA<DateTime>());
    });
  });

  group('ChatRoom.roomIdFor', () {
    test('is the same whoever starts the chat', () {
      final a = ChatRoom.roomIdFor(
          contextType: 'listing', contextId: 'L1', uidA: 'zed', uidB: 'amy');
      final b = ChatRoom.roomIdFor(
          contextType: 'listing', contextId: 'L1', uidA: 'amy', uidB: 'zed');
      expect(a, b);
      expect(a, 'listing_L1_amy_zed');
    });

    test('differs per post', () {
      final a = ChatRoom.roomIdFor(
          contextType: 'listing', contextId: 'L1', uidA: 'amy', uidB: 'zed');
      final b = ChatRoom.roomIdFor(
          contextType: 'lost_found_post', contextId: 'L1', uidA: 'amy', uidB: 'zed');
      expect(a, isNot(b));
    });
  });

  group('ChatMessage', () {
    test('new messages use a server timestamp and only allowed keys', () {
      final data = ChatMessage.newMessageData(senderId: 'alice-uid', text: 'Hi');
      expect(data.keys, unorderedEquals(['senderId', 'text', 'createdAt']));
      expect(data['createdAt'], isA<FieldValue>());
    });

    test('a pending createdAt reads as a recent time', () {
      final msg = ChatMessage.fromMap(
          {'senderId': 'a', 'text': 'x', 'createdAt': null}, 'm');
      expect(DateTime.now().difference(msg.createdAt).inSeconds, lessThan(5));
    });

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
