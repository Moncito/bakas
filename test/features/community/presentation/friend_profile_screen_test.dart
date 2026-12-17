import 'dart:io';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/presentation/friend_profile_screen.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/profile_square.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_analytics.dart';
import '../../../helpers/fake_friends_repository.dart';
import '../../../helpers/pump_app.dart';

// The test clock is Sunday 6 Dec 2026, noon (pump_app).

const _bea = PublicProfile(
  userId: 'bea',
  username: 'beasantos',
  displayName: 'Bea Santos',
  squareLight: SquareLight.green,
);

const _gym = SharedHabit(id: 'gym', name: 'Gym', color: '#1E8A3E');
const _japanese = SharedHabit(
  id: 'jp',
  name: 'Study Japanese',
  color: '#FBC433',
);

/// Gym every day from 20 Nov (17 days), Japanese since 1 Dec (6 days).
final SharedGrid _beaGrid = SharedGrid(
  habits: const [_gym, _japanese],
  checkIns: [
    for (var i = 0; i < 17; i++)
      (
        habitId: _gym.id,
        date: LocalDate.parse('2026-12-06').addDays(-i),
        frozen: false,
      ),
    for (var i = 0; i < 6; i++)
      (
        habitId: _japanese.id,
        date: LocalDate.parse('2026-12-06').addDays(-i),
        frozen: false,
      ),
  ],
);

void main() {
  late AppDatabase db;

  setUp(() => db = openTestDatabase());

  FakeFriendsRepository friends({
    PublicProfile profile = _bea,
    bool following = true,
  }) => FakeFriendsRepository(
    people: [profile],
    following: {if (following) profile.userId},
    grids: {profile.userId: _beaGrid},
  );

  Future<void> open(
    WidgetTester tester,
    FakeFriendsRepository fake, {
    String username = 'beasantos',
    FakeAnalytics? analytics,
  }) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      database: db,
      friends: fake,
      analytics: analytics,
    );
    container.read(appRouterProvider).go('/feed/u/$username');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  }

  testWidgets('a followed friend: grid, streak, habits and footer', (
    tester,
  ) async {
    await open(tester, friends());

    expect(find.byType(FriendProfileScreen), findsOneWidget);
    expect(find.text('Bea Santos'), findsOneWidget);
    expect(find.text('@beasantos · 17-day streak'), findsOneWidget);
    expect(
      tester.widget<ProfileSquare>(find.byType(ProfileSquare)).light,
      SquareLight.green,
    );
    expect(find.text('Following'), findsOneWidget);
    expect(find.text('Bea’s grid'), findsOneWidget);
    expect(find.text('Side by side'), findsOneWidget);
    expect(find.bySemanticsLabel('Bea’s last 26 weeks: 17 days lit'), findsOne);
    expect(find.text('Bea has shown up 17 days in a row.'), findsOneWidget);
    expect(find.text('Gym'), findsOneWidget);
    expect(find.text('17 DAYS'), findsOneWidget);
    expect(find.text('Study Japanese'), findsOneWidget);
    expect(find.text('6 DAYS'), findsOneWidget);
    expect(
      find.text(
        'You only see what Bea shares. Notes, moods and voice memos stay '
        'private.',
      ),
      findsOneWidget,
    );
    expect(find.text('Sabay days'), findsNothing);
  });

  testWidgets('the follow button is a pressed toggle for screen readers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester, friends());

    expect(
      tester.getSemantics(find.bySemanticsLabel('Following')),
      isSemantics(isButton: true, hasToggledState: true, isToggled: true),
    );
    semantics.dispose();
  });

  testWidgets('side by side: sabay days with the user’s own check-ins', (
    tester,
  ) async {
    final habit = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Morning run',
      icon: 'move',
      color: HabitColor.coral.hex,
    );
    for (final day in [
      '2026-11-01',
      '2026-12-04',
      '2026-12-05',
      '2026-12-06',
    ]) {
      await db.checkInsDao.checkIn(
        habitId: habit,
        userId: 'u1',
        date: LocalDate.parse(day),
      );
    }
    await open(tester, friends());

    await tester.tap(find.text('Side by side'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'You and Bea showed up on the same day 3 times. Those are your '
        'sabay days.',
      ),
      findsOneWidget,
    );
    expect(find.text('Sabay days'), findsOneWidget);
    expect(find.text('Bea'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(
      find.bySemanticsLabel('You and Bea, side by side: 3 sabay days'),
      findsOne,
    );

    await tester.tap(find.text('Bea’s grid'));
    await tester.pumpAndSettle();
    expect(find.text('Bea has shown up 17 days in a row.'), findsOneWidget);
  });

  testWidgets('without a display name: the @username', (tester) async {
    await open(
      tester,
      friends(
        profile: const PublicProfile(userId: 'bea', username: 'beasantos'),
      ),
    );

    expect(find.text('@beasantos’s grid'), findsOneWidget);
    expect(
      find.text('@beasantos has shown up 17 days in a row.'),
      findsOneWidget,
    );
  });

  testWidgets('not following: follow to see the grid', (tester) async {
    await open(tester, friends(following: false));

    expect(find.text('Bea Santos'), findsOneWidget);
    expect(find.text('@beasantos'), findsOneWidget);
    expect(find.text('Follow'), findsOneWidget);
    expect(find.text('Follow Bea to see their grid.'), findsOneWidget);
    expect(find.text('Side by side'), findsNothing);
    expect(find.text('Gym'), findsNothing);
    expect(find.textContaining('in a row'), findsNothing);
    expect(find.textContaining('You only see'), findsNothing);
  });

  testWidgets('following, but the grid is private', (tester) async {
    await open(
      tester,
      friends(
        profile: const PublicProfile(
          userId: 'bea',
          username: 'beasantos',
          displayName: 'Bea Santos',
          gridPublic: false,
        ),
      ),
    );

    expect(find.text('Following'), findsOneWidget);
    expect(find.text('Bea keeps their grid private.'), findsOneWidget);
    expect(find.text('@beasantos'), findsOneWidget);
    expect(find.text('Side by side'), findsNothing);
  });

  testWidgets('follow, then unfollow', (tester) async {
    final fake = friends(following: false);
    final analytics = FakeAnalytics();
    await open(tester, fake, analytics: analytics);

    await tester.tap(find.text('Follow'));
    await tester.pumpAndSettle();

    expect(fake.changes, [('bea', true)]);
    expect(analytics.last(AnalyticsEvent.followed), {'following': true});
    expect(find.text('Following'), findsOneWidget);
    expect(find.text('Bea has shown up 17 days in a row.'), findsOneWidget);

    await tester.tap(find.text('Following'));
    await tester.pumpAndSettle();

    expect(fake.changes, [('bea', true), ('bea', false)]);
    expect(analytics.last(AnalyticsEvent.followed), {'following': false});
    expect(find.text('Follow'), findsOneWidget);
    expect(find.text('Follow Bea to see their grid.'), findsOneWidget);
  });

  testWidgets('following fails offline: a short message', (tester) async {
    final fake = friends(following: false);
    final analytics = FakeAnalytics();
    await open(tester, fake, analytics: analytics);

    fake.failWith = const SocketException('x');
    await tester.tap(find.text('Follow'));
    await tester.pumpAndSettle();

    expect(find.text('You’re offline. Connect and try again.'), findsOneWidget);
    expect(find.text('Follow'), findsOneWidget);
    expect(fake.changes, isEmpty);
    expect(analytics.names, isNot(contains(AnalyticsEvent.followed)));
  });

  testWidgets('following fails: a short message', (tester) async {
    final fake = friends(following: false);
    await open(tester, fake);

    fake.failWith = Exception('x');
    await tester.tap(find.text('Follow'));
    await tester.pumpAndSettle();

    expect(find.text('Couldn’t save that. Try again.'), findsOneWidget);
  });

  testWidgets('⋯ › Block: confirm, block, then leave', (tester) async {
    final semantics = tester.ensureSemantics();
    final fake = friends();
    final analytics = FakeAnalytics();
    await open(tester, fake, analytics: analytics);

    await tester.tap(find.bySemanticsLabel('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Block Bea'));
    await tester.pumpAndSettle();
    expect(find.text('Block Bea?'), findsOneWidget);

    await tester.tap(find.widgetWithText(BakasButton, 'Block'));
    await tester.pumpAndSettle();

    expect(fake.blocks, [('bea', true)]);
    expect(fake.following, isEmpty);
    expect(analytics.names, contains(AnalyticsEvent.userBlocked));
    expect(find.byType(FriendProfileScreen), findsNothing);
    expect(find.text('Bea is blocked.'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('⋯ › Block, then Cancel: nothing changes', (tester) async {
    final semantics = tester.ensureSemantics();
    final fake = friends();
    await open(tester, fake);

    await tester.tap(find.bySemanticsLabel('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Block Bea'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(fake.blocks, isEmpty);
    expect(find.byType(FriendProfileScreen), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a failed block stays and says so', (tester) async {
    final semantics = tester.ensureSemantics();
    final fake = friends()..moderationFailWith = const SocketException('x');
    await open(tester, fake);

    await tester.tap(find.bySemanticsLabel('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Block Bea'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(BakasButton, 'Block'));
    await tester.pumpAndSettle();

    expect(find.byType(FriendProfileScreen), findsOneWidget);
    expect(find.text('You’re offline. Connect and try again.'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('blocked: Unblock instead of Follow, no grid', (tester) async {
    final semantics = tester.ensureSemantics();
    final fake = friends(following: false)..blockedIds.add('bea');
    final analytics = FakeAnalytics();
    await open(tester, fake, analytics: analytics);

    expect(find.text('You blocked Bea.'), findsOneWidget);
    expect(find.text('Follow'), findsNothing);
    expect(find.bySemanticsLabel('More options'), findsNothing);

    await tester.tap(find.text('Unblock'));
    await tester.pumpAndSettle();

    expect(fake.blocks, [('bea', false)]);
    expect(analytics.names, contains(AnalyticsEvent.userUnblocked));
    expect(find.text('Follow'), findsOneWidget);
    expect(find.text('Follow Bea to see their grid.'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('no such user', (tester) async {
    await open(tester, friends(), username: 'nobody');

    expect(find.byType(FriendProfileScreen), findsOneWidget);
    expect(find.text('No one is @nobody.'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
  });

  testWidgets('offline, then Try again', (tester) async {
    final fake = friends()..failWith = const SocketException('x');
    await open(tester, fake);

    expect(
      find.text('You’re offline. @beasantos’s grid needs a connection.'),
      findsOneWidget,
    );
    expect(find.text('Bea Santos'), findsNothing);

    fake.failWith = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Bea Santos'), findsOneWidget);
    expect(find.textContaining('offline'), findsNothing);
  });

  testWidgets('another error: a short message and Try again', (tester) async {
    await open(tester, friends()..failWith = Exception('x'));

    expect(find.text('Couldn’t load @beasantos’s profile.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('Back leaves the profile', (tester) async {
    await open(tester, friends());

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();

    expect(find.byType(FriendProfileScreen), findsNothing);
  });

  testWidgets('in Filipino', (tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      database: db,
      friends: friends(),
      locale: const Locale('fil'),
    );
    container.read(appRouterProvider).go('/feed/u/beasantos');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.text('Grid ni Bea'), findsOneWidget);
    expect(find.text('Fina-follow'), findsOneWidget);
  });
}
