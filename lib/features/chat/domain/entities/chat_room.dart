import 'package:cloud_firestore/cloud_firestore.dart';

/// What a chat is about. The values are stored in `chats/{id}.contextType`
/// and must match the list in firebase/firestore.rules.
abstract final class ChatContextType {
  static const listing = 'listing';
  static const lostFoundPost = 'lost_found_post';
}

/// Longest message the app sends; firestore.rules enforces the same limit.
const int maxChatMessageLength = 1000;

/// Shown when a participant's name is unknown.
const String fallbackParticipantName = 'Student';

class ChatRoom {
  final String id;
  final List<String> participants;

  /// uid -> display name, as each user was known when the room was created
  /// (or when they last opened it).
  final Map<String, String> participantNames;

  /// [ChatContextType] of the post the chat is about.
  final String contextType;

  /// Id of the listing or lost-and-found post the chat is about.
  final String contextId;

  /// Title of the post the chat is about (stored as `listingTitle` for all
  /// context types, for compatibility with older rooms).
  final String listingTitle;
  final String lastMessage;

  /// uid of the user who started the chat ('' for older rooms).
  final String createdBy;
  final DateTime updatedAt;
  final int unreadCount;

  ChatRoom({
    required this.id,
    required this.participants,
    this.participantNames = const {},
    this.contextType = ChatContextType.listing,
    required this.contextId,
    required this.listingTitle,
    required this.lastMessage,
    this.createdBy = '',
    required this.updatedAt,
    this.unreadCount = 0,
  });

  /// Deterministic room id: one room per post and pair of users, whoever
  /// starts it. firestore.rules checks new rooms use exactly this id.
  static String roomIdFor({
    required String contextType,
    required String contextId,
    required String uidA,
    required String uidB,
  }) {
    final pair = [uidA, uidB]..sort();
    return '${contextType}_${contextId}_${pair[0]}_${pair[1]}';
  }

  /// The participant who is not [myUid] ('' if there is none).
  String otherParticipant(String myUid) {
    return participants.firstWhere((id) => id != myUid, orElse: () => '');
  }

  /// Display name of [uid], or [fallbackParticipantName].
  String nameOf(String uid) {
    final name = participantNames[uid]?.trim() ?? '';
    return name.isEmpty ? fallbackParticipantName : name;
  }

  /// Display name of the participant who is not [myUid].
  String otherParticipantName(String myUid) => nameOf(otherParticipant(myUid));

  factory ChatRoom.fromMap(Map<String, dynamic> map, String docId) {
    final rawNames = map['participantNames'];
    return ChatRoom(
      id: docId,
      participants: List<String>.from(map['participants'] ?? []),
      participantNames: rawNames is Map
          ? {
              for (final e in rawNames.entries)
                if (e.key is String && e.value is String)
                  e.key as String: e.value as String,
            }
          : const {},
      contextType: map['contextType'] as String? ?? ChatContextType.listing,
      // Older rooms only have listingId.
      contextId: map['contextId'] as String? ?? map['listingId'] as String? ?? '',
      listingTitle: map['listingTitle'] as String? ?? 'Listing',
      lastMessage: map['lastMessage'] as String? ?? '',
      createdBy: map['createdBy'] as String? ?? '',
      // Pending server timestamps are null in local snapshots.
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      unreadCount: (map['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class ChatMessage {
  final String id;
  final String senderId;
  final String text;
  final DateTime createdAt;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    required this.createdAt,
  });

  /// Fields of a new message. `createdAt` is a server timestamp, so message
  /// order does not depend on the sender's clock. firestore.rules only
  /// accepts exactly these keys.
  static Map<String, dynamic> newMessageData({
    required String senderId,
    required String text,
  }) {
    return {
      'senderId': senderId,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'senderId': senderId,
      'text': text,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map, String docId) {
    return ChatMessage(
      id: docId,
      senderId: map['senderId'] ?? '',
      text: map['text'] ?? '',
      // A message we just sent has a pending server timestamp (null locally);
      // it is the newest message, so "now" is the right estimate. The query
      // already orders pending writes last (newest).
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
