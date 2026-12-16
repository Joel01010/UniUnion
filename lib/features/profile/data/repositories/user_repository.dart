import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../domain/entities/user_profile.dart';

const bool useMockData = false;

/// Reads and writes `users/{uid}` profile documents.
///
/// Firestore rules (firebase/firestore.rules) require on create that the doc
/// id and `uid` field equal the signed-in uid, the email is an allowed
/// address and `isVerified` is false; updates may not touch `uid`, `email`,
/// `isVerified` or `createdAt`.
class UserRepository {
  final FirebaseFirestore? _firestore;

  UserRepository(this._firestore);

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _firestore!.collection('users').doc(uid);

  /// Creates the profile doc on first sign-in, otherwise bumps `updatedAt`.
  Future<void> saveUser(UserProfile user) async {
    if (useMockData) return;
    final docRef = _doc(user.uid);
    final snapshot = await docRef.get();
    if (!snapshot.exists) {
      await docRef.set(user.toMap());
    } else {
      await docRef.update({
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  /// Builds a [UserProfile] from the Firebase Auth user and saves it.
  Future<void> saveFromAuthUser(User user) {
    final now = DateTime.now();
    final email = user.email ?? '';
    return saveUser(UserProfile(
      uid: user.uid,
      email: email,
      displayName: _displayNameFor(user.displayName, email),
      photoUrl: user.photoURL,
      createdAt: now,
      updatedAt: now,
    ));
  }

  /// Changes the display name in `users/{uid}`, creating the doc if missing.
  Future<void> updateDisplayName(User user, String displayName) async {
    if (useMockData) return;
    final docRef = _doc(user.uid);
    final snapshot = await docRef.get();
    if (!snapshot.exists) {
      final now = DateTime.now();
      await docRef.set(UserProfile(
        uid: user.uid,
        email: user.email ?? '',
        displayName: displayName,
        photoUrl: user.photoURL,
        createdAt: now,
        updatedAt: now,
      ).toMap());
    } else {
      await docRef.update({
        'displayName': displayName,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<UserProfile?> getUser(String uid) async {
    if (useMockData) return null;
    final doc = await _doc(uid).get();
    if (doc.exists && doc.data() != null) {
      return UserProfile.fromMap(doc.data()!);
    }
    return null;
  }

  static String _displayNameFor(String? displayName, String email) {
    if (displayName != null && displayName.trim().isNotEmpty) {
      return displayName.trim();
    }
    final at = email.indexOf('@');
    return at > 0 ? email.substring(0, at) : 'Student';
  }
}
