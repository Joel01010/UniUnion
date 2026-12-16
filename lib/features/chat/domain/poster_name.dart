/// Names of the students who post listings and lost-and-found / room posts.
///
/// Posts store the poster's display name when they are created
/// (`ownerName` on listings, `authorName` on lost_found_posts and
/// empty_class_posts) so other students can see who posted and a chat
/// started from a post can show the owner's name straight away.
library;

/// Shown when a poster's name is unknown (older posts have none).
const String fallbackPosterName = 'Student';

/// Longest name stored on a post; firestore.rules limits chat names to the
/// same length.
const int maxPosterNameLength = 100;

/// The name to store on a new post: [displayName] trimmed and capped at
/// [maxPosterNameLength] characters, or [fallbackPosterName] if empty.
String posterNameForNewPost(String? displayName) {
  final name = displayName?.trim() ?? '';
  if (name.isEmpty) return fallbackPosterName;
  return name.length > maxPosterNameLength
      ? name.substring(0, maxPosterNameLength)
      : name;
}

/// The name to show for a stored post name, or [fallbackPosterName].
String displayPosterName(String? storedName) {
  final name = storedName?.trim() ?? '';
  return name.isEmpty ? fallbackPosterName : name;
}

/// Reads a stored poster name; anything that is not a string reads as ''.
String readPosterName(Object? value) => value is String ? value.trim() : '';
