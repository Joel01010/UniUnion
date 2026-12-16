import 'package:cloud_firestore/cloud_firestore.dart';
import '../domain/report_target_type.dart';

/// Reports content and manages the current user's block list.
///
/// Firestore layout (the security rules accept exactly these keys):
/// - `reports/{autoId}`: reporterId, targetType, targetId, targetOwnerId,
///   reason (1..500 chars), createdAt. Create only.
/// - `users/{uid}/blocked/{blockedUid}`: blockedUid, createdAt.
class ModerationRepository {
  static const int maxReasonLength = 500;

  final FirebaseFirestore _firestore;
  final String? Function() _currentUid;

  ModerationRepository(this._firestore, this._currentUid);

  String _requireUid() {
    final uid = _currentUid();
    if (uid == null || uid.isEmpty) {
      throw StateError('Please sign in again to continue.');
    }
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _blockedRef(String uid) =>
      _firestore.collection('users').doc(uid).collection('blocked');

  /// Files a report. Clients cannot read reports back.
  Future<void> reportContent({
    required ReportTargetType targetType,
    required String targetId,
    required String targetOwnerId,
    required String reason,
  }) async {
    final uid = _requireUid();
    final cleanReason = clampReason(reason);
    if (cleanReason.isEmpty) {
      throw ArgumentError('Please choose a reason.');
    }
    if (targetId.isEmpty) {
      throw ArgumentError('This content can no longer be reported.');
    }
    await _firestore.collection('reports').add({
      'reporterId': uid,
      'targetType': targetType.value,
      'targetId': targetId,
      'targetOwnerId': targetOwnerId,
      'reason': cleanReason,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> blockUser(String blockedUid) async {
    final uid = _requireUid();
    if (blockedUid.isEmpty || blockedUid == uid) {
      throw ArgumentError('You cannot block this user.');
    }
    await _blockedRef(uid).doc(blockedUid).set({
      'blockedUid': blockedUid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> unblockUser(String blockedUid) async {
    final uid = _requireUid();
    if (blockedUid.isEmpty) return;
    await _blockedRef(uid).doc(blockedUid).delete();
  }

  /// Blocked users of the signed-in user, newest first.
  Stream<List<BlockedUser>> watchBlockedUsers() {
    final uid = _currentUid();
    if (uid == null || uid.isEmpty) return Stream.value(const []);
    return _blockedRef(uid).snapshots().map((snapshot) {
      final users = snapshot.docs.map((doc) {
        final createdAt = doc.data()['createdAt'];
        return BlockedUser(
          uid: doc.id,
          blockedAt: createdAt is Timestamp ? createdAt.toDate() : null,
        );
      }).toList();
      users.sort((a, b) {
        final at = a.blockedAt, bt = b.blockedAt;
        if (at == null && bt == null) return 0;
        if (at == null) return -1; // pending server timestamp = just now
        if (bt == null) return 1;
        return bt.compareTo(at);
      });
      return users;
    });
  }

  Stream<Set<String>> watchBlockedUserIds() =>
      watchBlockedUsers().map((users) => users.map((u) => u.uid).toSet());

  /// Trims [reason] and cuts it to [maxReasonLength] UTF-16 code units
  /// without splitting a surrogate pair.
  static String clampReason(String reason) {
    var r = reason.trim();
    if (r.length <= maxReasonLength) return r;
    r = r.substring(0, maxReasonLength);
    final last = r.codeUnitAt(r.length - 1);
    if (last >= 0xD800 && last <= 0xDBFF) r = r.substring(0, r.length - 1);
    return r.trimRight();
  }
}
