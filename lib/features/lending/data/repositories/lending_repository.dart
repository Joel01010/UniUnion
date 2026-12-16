import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/listing.dart';

class LendingRepository {
  final FirebaseFirestore _firestore;

  LendingRepository(this._firestore);

  CollectionReference<Map<String, dynamic>> get _listings =>
      _firestore.collection('listings');

  // Create Listing
  Future<void> createListing(Listing listing) async {
    final docRef = _listings.doc(listing.id.isEmpty ? null : listing.id);
    await docRef.set(listing.toMap());
  }

  /// Changes a listing's status (owner only, enforced by firestore.rules).
  Future<void> updateStatus(String listingId, ListingStatus status) async {
    await _listings.doc(listingId).update({
      'status': status.name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Get Listings Feed
  Stream<List<Listing>> getListings() {
    return _listings
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => Listing.fromMap(doc.data(), doc.id))
          // Hide legacy cash requests and any other unsupported listing kind.
          .where((listing) => listing.isSupported)
          .toList();
    });
  }
}

final lendingRepositoryProvider = Provider<LendingRepository>((ref) {
  return LendingRepository(FirebaseFirestore.instance);
});

final listingsFeedProvider = StreamProvider<List<Listing>>((ref) {
  return ref.watch(lendingRepositoryProvider).getListings();
});
