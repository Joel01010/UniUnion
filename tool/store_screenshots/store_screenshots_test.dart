// Renders Play Store phone screenshots (1080x1920) of the real app screens
// with sample data. Not part of `flutter test` (it lives outside test/).
//
// Regenerate with:
//   flutter test tool/store_screenshots --update-goldens
// Output: tool/store_screenshots/goldens/*.png
//
// The sample names, posts and messages below are made up.
//
// This runs as a test but lives outside test/, so the analyzer flags the
// test-only SharedPreferences call.
// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vit_chennai_student_utility/core/router/router.dart';
import 'package:vit_chennai_student_utility/core/theme/app_theme.dart';
import 'package:vit_chennai_student_utility/core/theme/theme_provider.dart';
import 'package:vit_chennai_student_utility/features/auth/domain/repositories/auth_service.dart';
import 'package:vit_chennai_student_utility/features/auth/presentation/providers/auth_provider.dart';
import 'package:vit_chennai_student_utility/features/chat/data/repositories/chat_repository.dart';
import 'package:vit_chennai_student_utility/features/chat/domain/entities/chat_room.dart';
import 'package:vit_chennai_student_utility/features/lending/data/repositories/lending_repository.dart';
import 'package:vit_chennai_student_utility/features/lending/domain/entities/listing.dart';
import 'package:vit_chennai_student_utility/features/locator/data/repositories/locator_repository.dart';
import 'package:vit_chennai_student_utility/features/locator/domain/entities/class_post.dart';
import 'package:vit_chennai_student_utility/features/moderation/presentation/providers/moderation_providers.dart';
import 'package:vit_chennai_student_utility/features/refind/data/repositories/refind_repository.dart';
import 'package:vit_chennai_student_utility/features/refind/domain/entities/lost_found_post.dart';

const _me = 'me';

class _User implements User {
  @override
  String get uid => _me;
  @override
  String? get email => 'aditi.r2024@vitstudent.ac.in';
  @override
  String? get displayName => 'Aditi R';
  @override
  String? get photoURL => null;
  @override
  bool get emailVerified => true;
  @override
  List<UserInfo> get providerData => const [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth implements AuthService {
  final User user = _User();
  @override
  Stream<User?> get authStateChanges => Stream.value(user);
  @override
  Stream<User?> get userChanges => Stream.value(user);
  @override
  User? get currentUser => user;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _now = DateTime.now();
DateTime _ago(Duration d) => _now.subtract(d);

final _listings = [
  Listing(
    id: 'l1', ownerId: 'u1', ownerName: 'Karthik S', type: ListingType.item,
    title: 'Casio fx-991ES calculator', category: ListingCategory.electronics,
    description: 'For the maths CAT this week. Return by Friday evening.',
    locationArea: 'AB1 lobby', status: ListingStatus.active,
    dueDate: _now.add(const Duration(days: 3)),
    createdAt: _ago(const Duration(minutes: 20)), updatedAt: _ago(const Duration(minutes: 20)),
  ),
  Listing(
    id: 'l2', ownerId: 'u2', ownerName: 'Meera J', type: ListingType.item,
    title: 'Lab coat, size M', category: ListingCategory.clothing,
    description: 'Clean lab coat for chemistry lab sessions.',
    locationArea: 'Hostel block C', status: ListingStatus.active,
    createdAt: _ago(const Duration(hours: 2)), updatedAt: _ago(const Duration(hours: 2)),
  ),
  Listing(
    id: 'l3', ownerId: 'u3', ownerName: 'Rahul P', type: ListingType.item,
    title: 'Data Structures textbook', category: ListingCategory.books,
    description: 'Cormen, 3rd edition. Happy to lend for the semester.',
    locationArea: 'Library', status: ListingStatus.active,
    createdAt: _ago(const Duration(hours: 5)), updatedAt: _ago(const Duration(hours: 5)),
  ),
  Listing(
    id: 'l4', ownerId: 'u4', ownerName: 'Sana K', type: ListingType.item,
    title: 'USB-C charger, 65 W', category: ListingCategory.accessories,
    description: 'Laptop charger, works with most USB-C laptops.',
    locationArea: 'AB2 food court', status: ListingStatus.active,
    createdAt: _ago(const Duration(days: 1)), updatedAt: _ago(const Duration(days: 1)),
  ),
];

final _rooms = [
  ClassPost(
    id: 'c1', authorId: 'u5', authorName: 'Vikram N', block: 'AB1', roomNumber: '305',
    spottedAt: _ago(const Duration(minutes: 8)), freeUntil: _now.add(const Duration(minutes: 50)),
    notes: 'Projector works, quiet floor.', expiresAt: _now.add(const Duration(hours: 1)),
    confirmationsCount: 3,
  ),
  ClassPost(
    id: 'c2', authorId: 'u6', authorName: 'Divya M', block: 'AB2', roomNumber: '112',
    spottedAt: _ago(const Duration(minutes: 25)), freeUntil: _now.add(const Duration(hours: 1)),
    notes: 'Good for group study.', expiresAt: _now.add(const Duration(hours: 1)),
    confirmationsCount: 1,
  ),
  ClassPost(
    id: 'c3', authorId: 'u7', authorName: 'Arjun T', block: 'AB3', roomNumber: '208',
    spottedAt: _ago(const Duration(minutes: 40)), expiresAt: _now.add(const Duration(minutes: 40)),
  ),
];

final _lostFound = [
  LostFoundPost(
    id: 'f1', authorId: 'u8', authorName: 'Nisha P', type: PostType.found,
    title: 'Black water bottle', description: 'Found near the AB1 lifts after the 2 PM class.',
    category: ItemCategory.accessories, tags: const ['bottle', 'black'],
    locationText: 'AB1, 3rd floor', status: PostStatus.open,
    dateTime: _ago(const Duration(hours: 1)), createdAt: _ago(const Duration(hours: 1)),
  ),
  LostFoundPost(
    id: 'f2', authorId: 'u9', authorName: 'Hari V', type: PostType.lost,
    title: 'Student ID card', description: 'Lost my ID card somewhere between the library and AB2.',
    category: ItemCategory.idCards, tags: const ['id card'],
    locationText: 'Library to AB2', status: PostStatus.open,
    dateTime: _ago(const Duration(hours: 3)), createdAt: _ago(const Duration(hours: 3)),
  ),
  LostFoundPost(
    id: 'f3', authorId: 'u10', authorName: 'Priya L', type: PostType.found,
    title: 'Wireless earbuds case', description: 'White case, no earbuds inside. Left at the food court.',
    category: ItemCategory.electronics, tags: const ['earbuds', 'white'],
    locationText: 'Food court', status: PostStatus.open,
    dateTime: _ago(const Duration(hours: 6)), createdAt: _ago(const Duration(hours: 6)),
  ),
];

final _chat = ChatRoom(
  id: 'r1', participants: const [_me, 'u1'],
  participantNames: const {_me: 'Aditi R', 'u1': 'Karthik S'},
  contextType: ChatContextType.listing, contextId: 'l1',
  listingTitle: 'Casio fx-991ES calculator',
  lastMessage: 'Great, see you at the AB1 lobby at 4!',
  createdBy: _me, updatedAt: _ago(const Duration(minutes: 2)),
);

// Newest first, as the chat repository returns them.
final _messages = [
  ChatMessage(id: 'm4', senderId: 'u1', text: 'Great, see you at the AB1 lobby at 4!', createdAt: _ago(const Duration(minutes: 2))),
  ChatMessage(id: 'm3', senderId: _me, text: 'Perfect, I will return it on Friday evening.', createdAt: _ago(const Duration(minutes: 5))),
  ChatMessage(id: 'm2', senderId: 'u1', text: 'Yes, you can take it after my class at 3.', createdAt: _ago(const Duration(minutes: 9))),
  ChatMessage(id: 'm1', senderId: _me, text: 'Hi! Is the calculator still free for Thursday?', createdAt: _ago(const Duration(minutes: 12))),
];

Future<void> _loadFonts() async {
  final cache = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<ByteData> f(String name) async =>
      ByteData.sublistView(await File('$cache/$name').readAsBytes());
  // Text styles with no font family fall back to the test font, which draws
  // boxes; on a phone they use Roboto, so load Roboto under those names too.
  for (final family in ['Roboto', 'FlutterTest', 'Ahem']) {
    final loader = FontLoader(family);
    for (final w in ['Regular', 'Medium', 'Bold', 'Light', 'Black']) {
      loader.addFont(f('Roboto-$w.ttf'));
    }
    await loader.load();
  }
  final icons = FontLoader('MaterialIcons')..addFont(f('MaterialIcons-Regular.otf'));
  await icons.load();
}

// The app bar title and button styles name no font family. A phone draws them
// in Roboto, but the test engine draws boxes, so name Roboto for the shots.
ThemeData _storeTheme() {
  final t = AppTheme.lightTheme;
  return t.copyWith(
    appBarTheme: t.appBarTheme.copyWith(
      titleTextStyle: t.appBarTheme.titleTextStyle?.copyWith(fontFamily: 'Roboto'),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: t.elevatedButtonTheme.style?.copyWith(
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontWeight: FontWeight.bold, fontSize: 16, fontFamily: 'Roboto'),
        ),
      ),
    ),
  );
}

Future<GoRouter> _pumpApp(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({
    'seen_onboarding': true,
    'accepted_terms_v1': true,
  });
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [
    sharedPreferencesProvider.overrideWithValue(prefs),
    authServiceProvider.overrideWithValue(_Auth()),
    listingsFeedProvider.overrideWith((ref) => Stream.value(_listings)),
    locatorFeedProvider.overrideWith((ref) => Stream.value(_rooms)),
    reFindFeedProvider.overrideWith((ref) => Stream.value(_lostFound)),
    blockedUserIdsProvider.overrideWith((ref) => Stream.value(<String>{})),
    blockedUsersProvider.overrideWith((ref) => Stream.value(const [])),
    myChatsProvider.overrideWith((ref, uid) => Stream.value([_chat])),
    chatRoomProvider.overrideWith((ref, id) => Stream.value(_chat)),
    chatMessagesProvider.overrideWith((ref, id) => Stream.value(_messages)),
  ]);
  addTearDown(container.dispose);
  final router = container.read(routerProvider);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: _storeTheme(),
      routerConfig: router,
    ),
  ));
  await tester.pumpAndSettle();
  return router;
}

Future<void> _shot(WidgetTester tester, GoRouter router, String location, String name,
    {Object? extra}) async {
  router.go(location, extra: extra);
  await tester.pumpAndSettle();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('store screenshots', (tester) async {
    // Draw real shadows instead of the test framework's solid outlines.
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    final router = await _pumpApp(tester);
    await _shot(tester, router, '/lending', '1_lendlink');
    await _shot(tester, router, '/lending/details', '2_listing_details', extra: _listings.first);
    await _shot(tester, router, '/locator', '3_roomradar');
    await _shot(tester, router, '/refind', '4_refind');
    await _shot(tester, router, '/chats', '5_chats');
    await _shot(tester, router, '/chats/r1', '6_chat', extra: _chat);
  });
}
