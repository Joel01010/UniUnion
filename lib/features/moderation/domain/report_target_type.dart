/// What kind of content a report points at.
///
/// [value] is the exact string stored in `reports/{id}.targetType`; the
/// Firestore rules only accept these values.
enum ReportTargetType {
  listing('listing'),
  lostFoundPost('lost_found_post'),
  emptyClassPost('empty_class_post'),
  chat('chat'),
  user('user');

  const ReportTargetType(this.value);

  final String value;
}

/// Reasons offered in the report dialog.
enum ReportReason {
  spam('Spam'),
  harassment('Harassment or hate'),
  inappropriate('Inappropriate or sexual content'),
  scam('Scam or fraud'),
  other('Other');

  const ReportReason(this.label);

  final String label;
}

/// A user the current user has blocked (`users/{uid}/blocked/{blockedUid}`).
class BlockedUser {
  final String uid;
  final DateTime? blockedAt;

  const BlockedUser({required this.uid, this.blockedAt});
}
