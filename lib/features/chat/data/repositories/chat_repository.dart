import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/chat_room.dart';

/// Chats live in `chats/{roomId}` with messages in
/// `chats/{roomId}/messages/{messageId}`. See firebase/firestore.rules.
class ChatRepository {
  final FirebaseFirestore _firestore;

  ChatRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> get _chats =>
      _firestore.collection('chats');

  Stream<List<ChatRoom>> getChatRooms(String userId) {
    return _chats
        .where('participants', arrayContains: userId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => ChatRoom.fromMap(doc.data(), doc.id)).toList();
    });
  }

  /// A single chat room (null if it does not exist).
  Stream<ChatRoom?> getRoom(String roomId) {
    return _chats.doc(roomId).snapshots().map((doc) {
      final data = doc.data();
      return data == null ? null : ChatRoom.fromMap(data, doc.id);
    });
  }

  /// Messages, newest first. Messages we just sent have a pending server
  /// timestamp; Firestore orders those after all confirmed ones (newest).
  Stream<List<ChatMessage>> getMessages(String roomId) {
    return _chats.doc(roomId).collection('messages')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => ChatMessage.fromMap(doc.data(), doc.id)).toList();
    });
  }

  /// Sends [text] (trimmed). Empty text is ignored; text longer than
  /// [maxChatMessageLength] throws an [ArgumentError].
  Future<void> sendMessage(String roomId, String senderId, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    if (trimmed.length > maxChatMessageLength) {
      throw ArgumentError(
          'Messages can be at most $maxChatMessageLength characters.');
    }

    final batch = _firestore.batch();
    final roomRef = _chats.doc(roomId);
    final messageRef = roomRef.collection('messages').doc();

    batch.set(messageRef,
        ChatMessage.newMessageData(senderId: senderId, text: trimmed));
    batch.update(roomRef, {
      'lastMessage': trimmed,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

  /// Returns the room between [myUid] and [otherUid] about one post, creating
  /// it if needed. Rooms have a deterministic id ([ChatRoom.roomIdFor]), so
  /// both users always end up in the same room.
  ///
  /// [otherName] is the post owner's name if known; it is replaced by the
  /// owner's own display name when they open the chat.
  Future<ChatRoom> getOrCreateRoom({
    required String myUid,
    required String? myName,
    required String otherUid,
    String? otherName,
    required String contextType,
    required String contextId,
    required String title,
  }) async {
    if (myUid.isEmpty || otherUid.isEmpty || myUid == otherUid) {
      throw ArgumentError('A chat needs two different users.');
    }
    final roomId = ChatRoom.roomIdFor(
      contextType: contextType,
      contextId: contextId,
      uidA: myUid,
      uidB: otherUid,
    );
    final ref = _chats.doc(roomId);
    final participants = [myUid, otherUid]..sort();
    final names = {
      myUid: _cleanName(myName),
      otherUid: _cleanName(otherName),
    };
    var safeTitle = title.trim();
    if (safeTitle.isEmpty) safeTitle = 'Post';
    if (safeTitle.length > 200) safeTitle = safeTitle.substring(0, 200);

    return _firestore.runTransaction<ChatRoom>((tx) async {
      final snap = await tx.get(ref);
      final existing = snap.data();
      if (existing != null) return ChatRoom.fromMap(existing, snap.id);

      tx.set(ref, {
        'participants': participants,
        'participantNames': names,
        'contextType': contextType,
        'contextId': contextId,
        'listingTitle': safeTitle,
        'lastMessage': '',
        'createdBy': myUid,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return ChatRoom(
        id: roomId,
        participants: participants,
        participantNames: names,
        contextType: contextType,
        contextId: contextId,
        listingTitle: safeTitle,
        lastMessage: '',
        createdBy: myUid,
        updatedAt: DateTime.now(),
      );
    });
  }

  /// Stores [name] as [uid]'s display name in the room (each user may only
  /// set their own entry).
  Future<void> setMyName(String roomId, String uid, String name) async {
    final clean = _cleanName(name);
    if (clean.isEmpty) return;
    await _chats.doc(roomId).update({'participantNames.$uid': clean});
  }

  /// Trimmed and at most 100 characters (the rules limit); '' if unknown.
  static String _cleanName(String? name) {
    final n = name?.trim() ?? '';
    return n.length > 100 ? n.substring(0, 100) : n;
  }
}

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(FirebaseFirestore.instance);
});

final myChatsProvider = StreamProvider.family<List<ChatRoom>, String>((ref, userId) {
  return ref.watch(chatRepositoryProvider).getChatRooms(userId);
});

final chatRoomProvider = StreamProvider.family<ChatRoom?, String>((ref, roomId) {
  return ref.watch(chatRepositoryProvider).getRoom(roomId);
});

final chatMessagesProvider = StreamProvider.family<List<ChatMessage>, String>((ref, roomId) {
  return ref.watch(chatRepositoryProvider).getMessages(roomId);
});
