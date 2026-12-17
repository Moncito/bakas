import 'dart:async';
import 'dart:io';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/presentation/blocked_people_screen.dart';
import 'package:bakas/features/profile/presentation/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_analytics.dart';
import '../../../helpers/fake_friends_repository.dart';
import '../../../helpers/pump_app.dart';

const _bea = PublicProfile(
  userId: 'bea',
  username: 'beasantos',
  displayName: 'Bea Santos',
  squareLight: SquareLight.green,
);

const _jun = PublicProfile(userId: 'jun', username: 'jun_delacruz');

/// Answers only when [answer] completes: until then the list is loading.
class _SlowFriends extends FakeFriendsRepository {
  final Completer<List<PublicProfile>> answer = Completer();

  @override
  Future<List<PublicProfile>> blocked({required String viewerId}) =>
      answer.future;
}

void main() {
  Future<void> open(
    WidgetTester tester,
    FakeFriendsRepository friends, {
    FakeAnalytics? analytics,
    bool settle = true,
  }) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      friends: friends,
      analytics: analytics,
    );
    container.read(appRouterProvider).go('/profile/settings/blocked');
    await tester.pump(const Duration(milliseconds: 50));
    if (settle) await tester.pumpAndSettle();
  }

  FakeFriendsRepository blocked() => FakeFriendsRepository(
    people: const [_bea, _jun],
    // Bea blocked last: she's first.
    blockedIds: ['jun', 'bea'],
  );

  testWidgets('Settings › PRIVACY opens Blocked people', (tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(tester, friends: blocked());
    container.read(appRouterProvider).go('/profile/settings');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Blocked people'));
    await tester.pumpAndSettle();

    expect(find.byType(BlockedPeopleScreen), findsOneWidget);
    expect(find.text('Bea Santos'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('lists the people blocked, the latest first', (tester) async {
    await open(tester, blocked());

    expect(
      find.descendant(
        of: find.byType(BlockedPeopleScreen),
        matching: find.text('Blocked people'),
      ),
      findsOneWidget,
    );
    expect(find.text('Bea Santos'), findsOneWidget);
    expect(find.text('@beasantos'), findsOneWidget);
    // No display name: the @username, once.
    expect(find.text('@jun_delacruz'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Bea Santos')).dy,
      lessThan(tester.getTopLeft(find.text('@jun_delacruz')).dy),
    );
    expect(find.text('Unblock'), findsNWidgets(2));
  });

  testWidgets('Unblock is named for screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, blocked());

    expect(
      tester.getSemantics(find.bySemanticsLabel('Unblock Bea Santos')),
      matchesSemantics(
        label: 'Unblock Bea Santos',
        isButton: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('Unblock takes the row away', (tester) async {
    final friends = blocked();
    final analytics = FakeAnalytics();
    await open(tester, friends, analytics: analytics);

    await tester.tap(find.text('Unblock').first);
    await tester.pumpAndSettle();

    expect(friends.blocks, [('bea', false)]);
    expect(find.text('Bea Santos'), findsNothing);
    expect(find.text('@jun_delacruz'), findsOneWidget);
    expect(analytics.names, contains(AnalyticsEvent.userUnblocked));

    await tester.tap(find.text('Unblock'));
    await tester.pumpAndSettle();
    expect(find.text('You haven’t blocked anyone.'), findsOneWidget);
  });

  testWidgets('a failed unblock puts the row back and says so', (
    tester,
  ) async {
    final friends = blocked();
    final analytics = FakeAnalytics();
    await open(tester, friends, analytics: analytics);

    friends.moderationFailWith = const SocketException('x');
    await tester.tap(find.text('Unblock').first);
    await tester.pumpAndSettle();

    expect(find.text('Bea Santos'), findsOneWidget);
    expect(find.text('You’re offline. Connect and try again.'), findsOneWidget);
    expect(analytics.names, isNot(contains(AnalyticsEvent.userUnblocked)));
  });

  testWidgets('nobody blocked: one line', (tester) async {
    await open(tester, FakeFriendsRepository());

    expect(find.text('You haven’t blocked anyone.'), findsOneWidget);
    expect(find.text('Unblock'), findsNothing);
  });

  testWidgets('while loading, a spinner', (tester) async {
    final friends = _SlowFriends();
    addTearDown(() {
      if (!friends.answer.isCompleted) friends.answer.complete(const []);
    });
    await open(tester, friends, settle: false);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(BlockedPeopleScreen), findsOneWidget);
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);

    friends.answer.complete(const [_bea]);
    await tester.pumpAndSettle();
    expect(find.text('Bea Santos'), findsOneWidget);
  });

  testWidgets('offline, then Try again', (tester) async {
    final friends = blocked()..failWith = const SocketException('x');
    await open(tester, friends);

    expect(
      find.text('You’re offline. Your blocked list needs a connection.'),
      findsOneWidget,
    );

    friends.failWith = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Bea Santos'), findsOneWidget);
  });

  testWidgets('another error: a short message', (tester) async {
    await open(tester, blocked()..failWith = Exception('x'));

    expect(find.text('Couldn’t load the people you blocked.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('in Filipino', (tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      friends: FakeFriendsRepository(),
      locale: const Locale('fil'),
    );
    container.read(appRouterProvider).go('/profile/settings/blocked');
    await tester.pumpAndSettle();

    expect(find.text('Mga na-block'), findsOneWidget);
    expect(find.text('Wala ka pang bina-block.'), findsOneWidget);
  });
}
