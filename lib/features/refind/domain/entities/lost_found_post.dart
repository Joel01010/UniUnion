import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../chat/domain/poster_name.dart';

enum PostType { lost, found }
enum PostStatus { open, resolved }
enum ItemCategory { electronics, stationery, idCards, accessories, books, other }

class LostFoundPost {
  final String id;
  final String authorId;

  /// Display name of the author when the post was created ('' on older
  /// posts). Use [authorDisplayName] to show it.
  final String authorName;
  final PostType type;
  final String title;
  final String description;
  final ItemCategory category;
  final List<String> tags;
  final String locationText;
  final GeoPoint? geo; // Using Firestore GeoPoint
  final List<String> imageUrls;
  final PostStatus status;
  final DateTime dateTime; // Lost/Found time
  final DateTime createdAt;

  LostFoundPost({
    required this.id,
    required this.authorId,
    this.authorName = '',
    required this.type,
    required this.title,
    required this.description,
    required this.category,
    required this.tags,
    required this.locationText,
    this.geo,
    this.imageUrls = const [],
    required this.status,
    required this.dateTime,
    required this.createdAt,
  });

  LostFoundPost copyWith({List<String>? imageUrls, PostStatus? status}) {
    return LostFoundPost(
      id: id,
      authorId: authorId,
      authorName: authorName,
      type: type,
      title: title,
      description: description,
      category: category,
      tags: tags,
      locationText: locationText,
      geo: geo,
      imageUrls: imageUrls ?? this.imageUrls,
      status: status ?? this.status,
      dateTime: dateTime,
      createdAt: createdAt,
    );
  }

  /// The author's name, or 'Student' for older posts without one.
  String get authorDisplayName => displayPosterName(authorName);

  /// Image URLs other users can load. Old posts may contain local file paths
  /// from the poster's phone; those are dropped.
  List<String> get remoteImageUrls =>
      imageUrls.where((u) => u.startsWith('http')).toList();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'authorId': authorId,
      'authorName': authorName,
      'type': type.name,
      'title': title,
      'description': description,
      'category': category.name,
      'tags': tags,
      'locationText': locationText,
      'geo': geo,
      'imageUrls': imageUrls,
      'status': status.name,
      'dateTime': Timestamp.fromDate(dateTime),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory LostFoundPost.fromMap(Map<String, dynamic> map, String docId) {
    return LostFoundPost(
      id: docId,
      authorId: map['authorId'] ?? '',
      authorName: readPosterName(map['authorName']),
      type: PostType.values.firstWhere((e) => e.name == map['type'], orElse: () => PostType.lost),
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      category: ItemCategory.values.firstWhere((e) => e.name == map['category'], orElse: () => ItemCategory.other),
      tags: List<String>.from(map['tags'] ?? []),
      locationText: map['locationText'] ?? '',
      geo: map['geo'] as GeoPoint?,
      imageUrls: List<String>.from(map['imageUrls'] ?? []),
      status: PostStatus.values.firstWhere((e) => e.name == map['status'], orElse: () => PostStatus.open),
      dateTime: (map['dateTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
