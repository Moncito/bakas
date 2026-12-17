import 'dart:async';
import 'dart:io';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/domain/moderation.dart';
import 'package:bakas/features/community/presentation/feed_screen.dart';
import 'package:bakas/features/community/presentation/find_friends_screen.dart';
import 'package:bakas/features/community/presentation/friend_profile_screen.dart';
import 'package:bakas/features/profile/presentation/community_guidelines_screen.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

const _migo = PublicProfile(
  userId: 'migo',
  username: 'migoreyes',
  displayName: 'Migo Reyes',
  squareLight: SquareLight.blue,
);

FeedPost _post({
  required String id,
  PublicProfile author = _bea,
  String habit = 'Gym',
  DateTime? createdAt,
  int streakDay = 61,
  int grooveCount = 7,
  bool grooved = false,
}) => FeedPost(
  id: id,
  author: author,
  habit: SharedHabit(id: '$id-habit', name: habit, color: '#1E8A3E'),
  date: LocalDate.parse('2026-12-06'),
  createdAt: createdAt ?? DateTime(2026, 12, 6, 10).toUtc(),
  photoPath: '${author.userId}/$id.jpg',
  streakDay: streakDay,
  strip: List.generate(feedStripDays, (i) => i.isEven),
  grooveCount: grooveCount,
  grooved: grooved,
);

/// Answers only when [answer] completes: until then the feed is loading.
class _SlowFriends extends FakeFriendsRepository {
  final Completer<FeedPage> answer = Completer();

  @override
  Future<FeedPage> feed({required String viewerId}) => answer.future;
}

void main() {
  Future<void> openFeed(
    WidgetTester tester, {
    FakeFriendsRepository? friends,
    FakeAnalytics? analytics,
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
    container.read(appRouterProvider).go('/feed');
    await tester.pumpAndSettle();
  }

  FakeFriendsRepository withPosts() => FakeFriendsRepository(
    people: const [_bea, _migo],
    following: {_bea.userId, _migo.userId},
    posts: [
      _post(id: 'p1'),
      _post(
        id: 'p2',
        author: _migo,
        habit: 'Read 20 pages',
        createdAt: DateTime(2026, 11, 20, 9).toUtc(),
        streakDay: 23,
        grooveCount: 12,
        grooved: true,
      ),
    ],
  );

  Finder groove() => find.bySemanticsLabel('Groove');

  group('EmptyFeed', () {
    testWidgets('shows EmptyFeed when following nobody', (tester) async {
      final semantics = tester.ensureSemantics();
      await openFeed(tester);

      expect(find.byType(FeedScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FeedScreen),
          matching: find.text('Friends'),
        ),
        findsOneWidget,
      );
      expect(find.text('Habits are easier sabay.'), findsOneWidget);
      expect(
        find.text(
          'Add your barkada to see each other’s grids grow. They only see '
          'what you choose to share.',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          'Two grids side by side with a shared glowing day',
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Find friends'), findsNothing);
      semantics.dispose();
    });

    testWidgets('says posts will come when following someone', (
      tester,
    ) async {
      await openFeed(
        tester,
        friends: FakeFriendsRepository(
          people: const [_bea],
          following: {_bea.userId},
        ),
      );

      expect(find.text('Habits are easier sabay.'), findsOneWidget);
      expect(
        find.text(
          'When friends share a photo with their check-in, it shows up here.',
        ),
        findsOneWidget,
      );
      expect(find.text('Find by username'), findsOneWidget);
    });

    testWidgets('the invite link and QR wait for the domain', (tester) async {
      await openFeed(tester);

      expect(find.text('Share my invite link'), findsNothing);
      expect(find.text('Scan QR'), findsNothing);
      final button = tester.widget<BakasButton>(
        find.widgetWithText(BakasButton, 'Find by username'),
      );
      expect(button.variant, BakasButtonVariant.primary);
      expect(button.icon, Icons.search_rounded);
    });

    testWidgets('Find by username opens FindFriends', (tester) async {
      await openFeed(tester);

      await tester.tap(find.text('Find by username'));
      await tester.pumpAndSettle();

      expect(find.byType(FindFriendsScreen), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.byType(FindFriendsScreen), findsNothing);
      expect(find.byType(FeedScreen), findsOneWidget);
    });

    testWidgets('pull to refresh loads posts shared since', (tester) async {
      final friends = FakeFriendsRepository(
        people: const [_bea],
        following: {_bea.userId},
      );
      await openFeed(tester, friends: friends);
      expect(find.text('Bea Santos'), findsNothing);

      friends.posts.add(_post(id: 'p1'));
      await tester.fling(
        find.text('Habits are easier sabay.'),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();

      expect(find.text('Bea Santos'), findsOneWidget);
    });
  });

  testWidgets('while loading, only the title', (tester) async {
    final friends = _SlowFriends();
    await openFeed(tester, friends: friends);

    expect(
      find.descendant(
        of: find.byType(FeedScreen),
        matching: find.text('Friends'),
      ),
      findsOneWidget,
    );
    expect(find.text('Habits are easier sabay.'), findsNothing);
    expect(find.text('Try again'), findsNothing);
    expect(groove(), findsNothing);

    friends.answer.complete(const FeedPage());
    await tester.pumpAndSettle();
    expect(find.text('Habits are easier sabay.'), findsOneWidget);
  });

  group('errors', () {
    testWidgets('offline, with Try again', (tester) async {
      final friends = withPosts()
        ..failWith = const SocketException('no network');
      await openFeed(tester, friends: friends);

      expect(
        find.text('You’re offline. Your friends’ posts need a connection.'),
        findsOneWidget,
      );
      expect(find.text('Bea Santos'), findsNothing);

      friends.failWith = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text('Bea Santos'), findsOneWidget);
      expect(find.textContaining('offline'), findsNothing);
    });

    testWidgets('another failure', (tester) async {
      await openFeed(
        tester,
        friends: withPosts()..failWith = Exception('server'),
      );

      expect(find.text('Couldn’t load your friends’ posts.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  group('posts', () {
    testWidgets('a card per post, newest first', (tester) async {
      final semantics = tester.ensureSemantics();
      await openFeed(tester, friends: withPosts());

      expect(find.text('Bea Santos'), findsOneWidget);
      expect(find.text('GYM · DAY 61 · 2H AGO'), findsOneWidget);
      expect(find.bySemanticsLabel('Bea’s photo for Gym'), findsOneWidget);

      expect(
        find.text('Migo Reyes', skipOffstage: false),
        findsOneWidget,
      );
      // Older than a week: the date.
      expect(
        find.text('READ 20 PAGES · DAY 23 · NOV 20', skipOffstage: false),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(find.text('Bea Santos')).dy,
        lessThan(
          tester.getTopLeft(find.text('Migo Reyes', skipOffstage: false)).dy,
        ),
      );
      expect(find.text('Groove · 7'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('Find friends opens FindFriends', (tester) async {
      await openFeed(tester, friends: withPosts());

      await tester.tap(find.bySemanticsLabel('Find friends'));
      await tester.pumpAndSettle();

      expect(find.byType(FindFriendsScreen), findsOneWidget);
    });

    testWidgets("tapping a name opens the friend's profile", (tester) async {
      await openFeed(tester, friends: withPosts());

      await tester.tap(find.text('Bea Santos'));
      await tester.pumpAndSettle();

      expect(find.byType(FriendProfileScreen), findsOneWidget);
      expect(
        tester
            .widget<FriendProfileScreen>(find.byType(FriendProfileScreen))
            .username,
        'beasantos',
      );
    });

    testWidgets('groove adds one and is pressed', (tester) async {
      final semantics = tester.ensureSemantics();
      final friends = withPosts();
      final analytics = FakeAnalytics();
      await openFeed(tester, friends: friends, analytics: analytics);

      expect(
        tester.getSemantics(groove().first),
        matchesSemantics(
          label: 'Groove',
          value: '7',
          isButton: true,
          hasToggledState: true,
          hasTapAction: true,
        ),
      );

      await tester.tap(groove().first);
      await tester.pumpAndSettle();

      expect(find.text('Groove · 8'), findsOneWidget);
      expect(
        tester.getSemantics(groove().first),
        matchesSemantics(
          label: 'Groove',
          value: '8',
          isButton: true,
          hasToggledState: true,
          isToggled: true,
          hasTapAction: true,
        ),
      );
      expect(friends.grooves, [('p1', true)]);
      expect(analytics.names, contains(AnalyticsEvent.grooved));
      semantics.dispose();
    });

    testWidgets('taking a groove back sends no event', (tester) async {
      final friends = withPosts();
      final analytics = FakeAnalytics();
      await openFeed(tester, friends: friends, analytics: analytics);

      await tester.ensureVisible(find.text('Groove · 12', skipOffstage: false));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Groove · 12'));
      await tester.pumpAndSettle();

      expect(find.text('Groove · 11'), findsOneWidget);
      expect(friends.grooves, [('p2', false)]);
      expect(analytics.names, isNot(contains(AnalyticsEvent.grooved)));
    });

    testWidgets('a failed groove goes back as it was', (tester) async {
      final friends = withPosts()
        ..grooveFailWith = const SocketException('no network');
      final analytics = FakeAnalytics();
      await openFeed(tester, friends: friends, analytics: analytics);

      await tester.tap(find.text('Groove · 7'));
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('Groove · 7'), findsOneWidget);
      expect(find.text('Groove · 8'), findsNothing);
      expect(analytics.names, isNot(contains(AnalyticsEvent.grooved)));
      expect(
        tester.getSemantics(groove().first),
        matchesSemantics(
          label: 'Groove',
          value: '7',
          isButton: true,
          hasToggledState: true,
          hasTapAction: true,
        ),
      );
    });
  });
  group('⋯ more options', () {
    Finder more() => find.bySemanticsLabel('More options: report or block');

    Future<void> openMore(WidgetTester tester, {int card = 0}) async {
      await tester.tap(more().at(card));
      await tester.pumpAndSettle();
    }

    testWidgets('offers hide, report and block', (tester) async {
      final semantics = tester.ensureSemantics();
      await openFeed(tester, friends: withPosts());

      expect(more(), findsNWidgets(2));
      expect(
        tester.getSemantics(more().first),
        matchesSemantics(
          label: 'More options: report or block',
          isButton: true,
          hasTapAction: true,
        ),
      );
      await openMore(tester);

      expect(find.text('Hide this post'), findsOneWidget);
      expect(find.text('Report'), findsOneWidget);
      expect(find.text('Block Bea'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('Hide this post takes the card away', (tester) async {
      final semantics = tester.ensureSemantics();
      final friends = withPosts();
      final analytics = FakeAnalytics();
      await openFeed(tester, friends: friends, analytics: analytics);

      await openMore(tester);
      await tester.tap(find.text('Hide this post'));
      await tester.pumpAndSettle();

      expect(friends.hidden, ['p1']);
      expect(find.text('Bea Santos'), findsNothing);
      expect(find.text('Migo Reyes', skipOffstage: false), findsOneWidget);
      expect(analytics.names, contains(AnalyticsEvent.postHidden));
      semantics.dispose();
    });

    testWidgets('a failed hide puts the card back and says so', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final friends = withPosts()
        ..moderationFailWith = const SocketException('no network');
      final analytics = FakeAnalytics();
      await openFeed(tester, friends: friends, analytics: analytics);

      await openMore(tester);
      await tester.tap(find.text('Hide this post'));
      await tester.pumpAndSettle();

      expect(find.text('Bea Santos'), findsOneWidget);
      expect(
        find.text('You’re offline. Connect and try again.'),
        findsOneWidget,
      );
      expect(analytics.names, isNot(contains(AnalyticsEvent.postHidden)));
      semantics.dispose();
    });

    testWidgets('Report: a reason reports it and takes the card away', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final friends = withPosts();
      final analytics = FakeAnalytics();
      await openFeed(tester, friends: friends, analytics: analytics);

      await openMore(tester);
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();

      expect(find.text('Why are you reporting this?'), findsOneWidget);
      for (final reason in [
        'Spam',
        'Nudity or sexual content',
        'Harassment or hate',
        'Violence or self-harm',
        'Something else',
      ]) {
        expect(find.text(reason), findsOneWidget);
      }
      expect(
        find.text(
          'Reports are anonymous. We review them against our community '
          'guidelines.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Harassment or hate'));
      await tester.pumpAndSettle();

      expect(friends.reports, [('p1', ReportReason.harassment)]);
      expect(find.text('Bea Santos'), findsNothing);
      expect(
        find.text('Thanks for telling us. You won’t see this post again.'),
        findsOneWidget,
      );
      expect(analytics.last(AnalyticsEvent.postReported), {
        'reason': 'harassment',
      });
      semantics.dispose();
    });

    testWidgets('closing the reasons reports nothing', (tester) async {
      final semantics = tester.ensureSemantics();
      final friends = withPosts();
      await openFeed(tester, friends: friends);

      await openMore(tester);
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(friends.reports, isEmpty);
      expect(find.text('Bea Santos'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the report sheet opens the community guidelines', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final friends = withPosts();
      await openFeed(tester, friends: friends);

      await openMore(tester);
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Read the community guidelines'));
      await tester.pumpAndSettle();

      expect(find.byType(CommunityGuidelinesScreen), findsOneWidget);
      expect(friends.reports, isEmpty);
      semantics.dispose();
    });

    testWidgets('a failed report puts the card back', (tester) async {
      final semantics = tester.ensureSemantics();
      final friends = withPosts()
        ..moderationFailWith = Exception('server says no');
      await openFeed(tester, friends: friends);

      await openMore(tester);
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Spam'));
      await tester.pumpAndSettle();

      expect(find.text('Bea Santos'), findsOneWidget);
      expect(find.text('Couldn’t do that. Try again.'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('Block: confirm, then all their posts go', (tester) async {
      final semantics = tester.ensureSemantics();
      final friends = withPosts()
        ..posts.add(_post(id: 'p3', habit: 'Study Japanese'));
      final analytics = FakeAnalytics();
      await openFeed(tester, friends: friends, analytics: analytics);
      expect(find.text('Bea Santos', skipOffstage: false), findsNWidgets(2));

      await openMore(tester);
      await tester.tap(find.text('Block Bea'));
      await tester.pumpAndSettle();

      expect(find.text('Block Bea?'), findsOneWidget);
      expect(
        find.text(
          'They won’t be able to find you, follow you or see your grid, and '
          'you won’t see theirs. You’ll both stop following each other. You '
          'can unblock them in Settings.',
        ),
        findsOneWidget,
      );
      final loads = friends.feedLoads;
      await tester.tap(find.widgetWithText(BakasButton, 'Block'));
      await tester.pumpAndSettle();

      expect(friends.blocks, [('bea', true)]);
      expect(friends.following, isNot(contains('bea')));
      expect(find.text('Bea Santos', skipOffstage: false), findsNothing);
      expect(find.text('Migo Reyes'), findsOneWidget);
      expect(find.text('Bea is blocked.'), findsOneWidget);
      expect(friends.feedLoads, greaterThan(loads));
      expect(analytics.names, contains(AnalyticsEvent.userBlocked));
      semantics.dispose();
    });

    testWidgets('Block: Cancel keeps everything', (tester) async {
      final semantics = tester.ensureSemantics();
      final friends = withPosts();
      await openFeed(tester, friends: friends);

      await openMore(tester);
      await tester.tap(find.text('Block Bea'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(friends.blocks, isEmpty);
      expect(find.text('Bea Santos'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('a failed block puts their posts back', (tester) async {
      final semantics = tester.ensureSemantics();
      final friends = withPosts()
        ..moderationFailWith = const SocketException('no network');
      await openFeed(tester, friends: friends);

      await openMore(tester);
      await tester.tap(find.text('Block Bea'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(BakasButton, 'Block'));
      await tester.pumpAndSettle();

      expect(find.text('Bea Santos'), findsOneWidget);
      expect(find.text('Bea is blocked.'), findsNothing);
      expect(
        find.text('You’re offline. Connect and try again.'),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });
}
