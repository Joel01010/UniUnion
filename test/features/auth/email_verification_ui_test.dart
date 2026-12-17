import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:vit_chennai_student_utility/features/auth/domain/repositories/auth_service.dart';
import 'package:vit_chennai_student_utility/features/auth/presentation/providers/auth_provider.dart';
import 'package:vit_chennai_student_utility/features/auth/presentation/providers/email_verification_provider.dart';
import 'package:vit_chennai_student_utility/features/auth/presentation/require_verified_email.dart';
import 'package:vit_chennai_student_utility/features/auth/presentation/verify_email_screen.dart';

class _FakeUser implements User {
  _FakeUser(this.emailVerified);

  @override
  bool emailVerified;

  @override
  String get uid => 'una';

  @override
  String? get email => 'una@vitstudent.ac.in';

  @override
  List<UserInfo> get providerData => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuth implements AuthService {
  _FakeAuth({bool verified = false}) : user = _FakeUser(verified);

  final _FakeUser user;
  final _changes = StreamController<User?>.broadcast();
  int reloads = 0;
  int sends = 0;
  bool verifyOnNextReload = false;
  bool rateLimited = false;
  bool signedOut = false;

  @override
  Stream<User?> get authStateChanges => _changes.stream;

  @override
  Stream<User?> get userChanges => _changes.stream;

  @override
  User? get currentUser => signedOut ? null : user;

  @override
  Future<bool> reloadUser() async {
    reloads++;
    if (verifyOnNextReload) user.emailVerified = true;
    return user.emailVerified;
  }

  @override
  Future<void> sendEmailVerification() async {
    if (rateLimited) throw const TooManyRequestsException();
    sends++;
  }

  @override
  Future<void> signOut() async {
    signedOut = true;
    _changes.add(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app(_FakeAuth auth, {bool justSignedUp = false}) {
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (context, state) => Scaffold(
          body: Consumer(
            builder: (context, ref, _) => Column(children: [
              TextButton(
                onPressed: () => context.push(verifyEmailRoute),
                child: const Text('open verify'),
              ),
              TextButton(
                onPressed: () {
                  if (ensureEmailVerified(context, ref, action: 'send messages')) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(const SnackBar(content: Text('sent')));
                  }
                },
                child: const Text('send'),
              ),
            ]),
          ),
        ),
      ),
      GoRoute(path: '/lending', builder: (context, state) => const Text('lending')),
      GoRoute(path: verifyEmailRoute, builder: (context, state) => const VerifyEmailScreen()),
    ],
  );
  final container = ProviderContainer(
    overrides: [authServiceProvider.overrideWithValue(auth)],
  );
  if (justSignedUp) container.read(verifyEmailPromptProvider.notifier).request();
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(routerConfig: router),
  );
}

/// Pumps the app on a phone-sized screen so every button is on-screen.
Future<void> _pump(WidgetTester tester, _FakeAuth auth, {bool justSignedUp = false}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(auth, justSignedUp: justSignedUp));
}

void main() {
  testWidgets('unverified user gets a Verify SnackBar instead of the action', (tester) async {
    final auth = _FakeAuth();
    await _pump(tester, auth);
    await tester.tap(find.text('send'));
    await tester.pumpAndSettle();
    expect(find.text('Verify your college email to send messages.'), findsOneWidget);
    expect(find.text('sent'), findsNothing);

    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(find.text('Check your inbox'), findsOneWidget);
    expect(find.textContaining('una@vitstudent.ac.in'), findsOneWidget);
  });

  testWidgets('verified user can act', (tester) async {
    final auth = _FakeAuth(verified: true);
    await _pump(tester, auth);
    await tester.tap(find.text('send'));
    await tester.pumpAndSettle();
    expect(find.text('sent'), findsOneWidget);
  });

  testWidgets("I've verified reloads the user and goes back once verified", (tester) async {
    final auth = _FakeAuth();
    await _pump(tester, auth);
    await tester.tap(find.text('open verify'));
    await tester.pumpAndSettle();

    await tester.tap(find.text("I've verified"));
    await tester.pump();
    expect(auth.reloads, greaterThanOrEqualTo(1));
    expect(find.textContaining('Not verified yet'), findsOneWidget);
    expect(find.text('Check your inbox'), findsOneWidget);

    auth.verifyOnNextReload = true;
    await tester.tap(find.text("I've verified"));
    await tester.pumpAndSettle();
    expect(find.text('Check your inbox'), findsNothing);
    expect(find.text('open verify'), findsOneWidget);

    // Now the gated action goes through.
    await tester.tap(find.text('send'));
    await tester.pumpAndSettle();
    expect(find.text('sent'), findsOneWidget);
  });

  testWidgets('Resend email has a 60-second cooldown', (tester) async {
    final auth = _FakeAuth();
    await _pump(tester, auth);
    await tester.tap(find.text('open verify'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Resend email'));
    await tester.pump();
    expect(auth.sends, 1);
    expect(find.text('Resend email in 60s'), findsOneWidget);

    await tester.tap(find.text('Resend email in 60s'));
    await tester.pump();
    expect(auth.sends, 1);

    await tester.pump(const Duration(seconds: 60));
    expect(find.text('Resend email'), findsOneWidget);
  });

  testWidgets('Resend handles too-many-requests', (tester) async {
    final auth = _FakeAuth()..rateLimited = true;
    await _pump(tester, auth);
    await tester.tap(find.text('open verify'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Resend email'));
    await tester.pump();
    expect(find.textContaining('Too many emails sent'), findsOneWidget);
    expect(find.text('Resend email in 60s'), findsOneWidget);
    await tester.pump(const Duration(seconds: 60));
  });

  testWidgets('right after sign-up the resend button starts on cooldown', (tester) async {
    final auth = _FakeAuth();
    await _pump(tester, auth, justSignedUp: true);
    await tester.tap(find.text('open verify'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Resend email in'), findsOneWidget);
    await tester.pump(const Duration(seconds: 60));
  });

  testWidgets('Use a different account signs out', (tester) async {
    final auth = _FakeAuth();
    await _pump(tester, auth);
    await tester.tap(find.text('open verify'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use a different account'));
    await tester.pump();
    expect(auth.signedOut, isTrue);
  });
}
