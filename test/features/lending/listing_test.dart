import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vit_chennai_student_utility/features/lending/domain/entities/listing.dart';

void main() {
  group('Listing', () {
    final createdAt = DateTime(2026, 3, 14, 10, 30);
    final updatedAt = DateTime(2026, 3, 14, 11);

    Listing buildListing({String ownerName = ''}) => Listing(
          id: 'listing-1',
          ownerId: 'user-42',
          ownerName: ownerName,
          type: ListingType.item,
          title: 'Calculator',
          description: 'fx-991EX for the exam',
          category: ListingCategory.stationery,
          locationArea: 'Library',
          status: ListingStatus.active,
          createdAt: createdAt,
          updatedAt: updatedAt,
        );

    test('toMap stores the owner name', () {
      final map = buildListing(ownerName: 'Asha Rao').toMap();

      expect(map['ownerId'], 'user-42');
      expect(map['ownerName'], 'Asha Rao');
      expect(map['type'], 'item');
      expect(map['status'], 'active');
      expect(map['createdAt'], Timestamp.fromDate(createdAt));
    });

    test('round-trips through toMap/fromMap with an owner name', () {
      final original = buildListing(ownerName: 'Asha Rao');

      final restored = Listing.fromMap(original.toMap(), original.id);

      expect(restored.id, original.id);
      expect(restored.ownerId, original.ownerId);
      expect(restored.ownerName, 'Asha Rao');
      expect(restored.ownerDisplayName, 'Asha Rao');
      expect(restored.title, original.title);
      expect(restored.description, original.description);
      expect(restored.category, original.category);
      expect(restored.locationArea, original.locationArea);
      expect(restored.status, original.status);
      expect(restored.createdAt, original.createdAt);
      expect(restored.updatedAt, original.updatedAt);
      expect(restored.isSupported, isTrue);
    });

    test('older listings without ownerName read as Student', () {
      final map = buildListing().toMap()..remove('ownerName');

      final restored = Listing.fromMap(map, 'doc-id');

      expect(restored.id, 'doc-id');
      expect(restored.ownerName, '');
      expect(restored.ownerDisplayName, 'Student');
    });

    test('a non-string ownerName is ignored', () {
      final map = buildListing().toMap()..['ownerName'] = 7;

      expect(Listing.fromMap(map, 'doc-id').ownerDisplayName, 'Student');
    });

    test('closed status round-trips', () {
      final map = buildListing().toMap()..['status'] = 'closed';

      expect(Listing.fromMap(map, 'doc-id').status, ListingStatus.closed);
    });

    test('legacy cash requests are unsupported', () {
      final map = buildListing().toMap()..['type'] = 'money';

      expect(Listing.fromMap(map, 'doc-id').isSupported, isFalse);
    });
  });
}
