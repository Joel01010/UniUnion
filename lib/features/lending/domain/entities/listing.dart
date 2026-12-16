import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../chat/domain/poster_name.dart';

/// Only physical items can be lent. [unsupported] marks legacy documents
/// (for example old peer-to-peer cash requests with type 'money') that must
/// never be shown; feeds filter them out via [Listing.isSupported].
enum ListingType { item, unsupported }
enum ListingStatus { active, paused, closed }
enum ListingCategory { electronics, stationery, clothing, accessories, books, other }

class Listing {
  final String id;
  final String ownerId;

  /// Display name of the owner when the listing was posted ('' on older
  /// listings). Use [ownerDisplayName] to show it.
  final String ownerName;
  final ListingType type;
  final String title;
  final String description;
  final ListingCategory category;
  final double? deposit;
  final DateTime? dueDate;
  final String locationArea;
  final List<String> imageUrls;
  final ListingStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  Listing({
    required this.id,
    required this.ownerId,
    this.ownerName = '',
    required this.type,
    required this.title,
    required this.description,
    required this.category,
    this.deposit,
    this.dueDate,
    required this.locationArea,
    this.imageUrls = const [],
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'ownerId': ownerId,
      'ownerName': ownerName,
      'type': type.name,
      'title': title,
      'description': description,
      'category': category.name,
      'deposit': deposit,
      'dueDate': dueDate != null ? Timestamp.fromDate(dueDate!) : null,
      'locationArea': locationArea,
      'imageUrls': imageUrls,
      'status': status.name,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  /// The owner's name, or 'Student' for older listings without one.
  String get ownerDisplayName => displayPosterName(ownerName);

  /// False for legacy or unknown listing kinds (e.g. cash requests).
  bool get isSupported => type == ListingType.item;

  static ListingType _parseType(Map<String, dynamic> map) {
    final rawType = map['type'];
    // Legacy cash-lending documents: type 'money' or category 'money'.
    if (map['category'] == 'money') return ListingType.unsupported;
    if (rawType == null || rawType == ListingType.item.name) return ListingType.item;
    return ListingType.unsupported;
  }

  static DateTime _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  factory Listing.fromMap(Map<String, dynamic> map, String docId) {
    return Listing(
      id: docId,
      ownerId: map['ownerId'] ?? '',
      ownerName: readPosterName(map['ownerName']),
      type: _parseType(map),
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      category: ListingCategory.values.firstWhere((e) => e.name == map['category'], orElse: () => ListingCategory.other),
      deposit: (map['deposit'] as num?)?.toDouble(),
      dueDate: (map['dueDate'] as Timestamp?)?.toDate(),
      locationArea: map['locationArea'] ?? '',
      imageUrls: List<String>.from(map['imageUrls'] ?? []),
      status: ListingStatus.values.firstWhere((e) => e.name == map['status'], orElse: () => ListingStatus.active),
      createdAt: _parseDate(map['createdAt']),
      updatedAt: _parseDate(map['updatedAt'] ?? map['createdAt']),
    );
  }
}
