import 'dart:async';
import 'dart:io';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/community/domain/community.dart';
import 'package:bakas/features/community/presentation/communities_view.dart';
import 'package:bakas/features/community/presentation/community_screen.dart';
import 'package:bakas/features/community/presentation/feed_screen.dart';
import 'package:bakas/features/community/presentation/friend_profile_screen.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_tab_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../helpers/fake_analytics.dart';
import '../../../helpers/fake_friends_repository.dart';
import '../../../helpers/pump_app.dart';
import 'community_fixtures.dart';

/// Answers only when [answer] completes: until then the page is loading.
class _SlowFriends extends FakeFriendsRepository {
  final Completer<CommunityPage?> answer = Completer();

  @override
  Future<CommunityPage?> communityPage(
    String slug, {
    required String viewerId,
  }) => answer.future;
}

void main() {
  late GoRouter router;

  Future<void> openCommunity(
    WidgetTester tester, {
    String slug = 'gym-rats-ph',
    FakeFriendsRepository? friends,
    FakeAnalytics? analytics,
  }) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      friends: friends ?? communitiesFriends(),
      analytics: analytics,
    );
    router = container.read(appRouterProvider)..go('/feed');
    await tester.pumpAndSettle();
    unawaited(router.push('/feed/communities/$slug'));
    await tester.pumpAndSettle();
  }

  Finder joinButton() => find.bySemanticsLabel(RegExp(r'^Join(ed)?$'));

  Finder more() => find.bySemanticsLabel('More options: report or block');

  group('a joined community', () {
    testWidgets('its square, name, members, about and Joined', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openCommunity(tester);

      expect(find.byType(CommunityScreen), findsOneWidget);
      // Over the tab bar.
      expect(find.byType(BakasTabBar), findsNothing);
      expect(find.text('G'), findsOneWidget);
      expect(find.text('Gym rats PH'), findsOneWidget);
      expect(find.text('1,204 MEMBERS · GYM'), findsOneWidget);
      expect(
        find.text('Show up, lift, leave a bakas. Any gym, any level.'),
        findsOneWidget,
      );
      expect(find.text('Joined'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(
        tester.getSemantics(joinButton()),
        matchesSemantics(
          label: 'Joined',
          isButton: true,
          hasToggledState: true,
          isToggled: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets("the members' posts, as in the feed", (tester) async {
      await openCommunity(tester);

      expect(find.text('Paolo Cruz'), findsOneWidget);
      expect(find.text('GYM · DAY 9 · 2H AGO'), findsOneWidget);
      expect(find.text('Groove · 4'), findsOneWidget);
      expect(find.text('Bea Santos', skipOffstage: false), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Paolo Cruz')).dy,
        lessThan(
          tester.getTopLeft(find.text('Bea Santos', skipOffstage: false)).dy,
        ),
      );
    });

    testWidgets("a name opens that person's profile", (tester) async {
      await openCommunity(tester);

      await tester.tap(find.text('Paolo Cruz'));
      await tester.pumpAndSettle();

      expect(
        tester
            .widget<FriendProfileScreen>(find.byType(FriendProfileScreen))
            .username,
        'paolocruz',
      );
    });

    testWidgets('groove adds one', (tester) async {
      final friends = communitiesFriends();
      final analytics = FakeAnalytics();
      await openCommunity(tester, friends: friends, analytics: analytics);

      await tester.tap(find.text('Groove · 4'));
      await tester.pumpAndSettle();

      expect(find.text('Groove · 5'), findsOneWidget);
      expect(friends.grooves, [('g1', true)]);
      expect(analytics.names, contains(AnalyticsEvent.grooved));
    });

    testWidgets('a failed groove goes back', (tester) async {
      final friends = communitiesFriends()
        ..grooveFailWith = const SocketException('no network');
      await openCommunity(tester, friends: friends);

      await tester.tap(find.text('Groove · 4'));
      await tester.pumpAndSettle();

      expect(find.text('Groove · 4'), findsOneWidget);
      expect(find.text('Groove · 5'), findsNothing);
    });

    testWidgets('⋯ › Hide this post takes the card away', (tester) async {
      final semantics = tester.ensureSemantics();
      final friends = communitiesFriends();
      final analytics = FakeAnalytics();
      await openCommunity(tester, friends: friends, analytics: analytics);

      await tester.tap(more().first);
      await tester.pumpAndSettle();
      expect(find.text('Hide this post'), findsOneWidget);
      expect(find.text('Report'), findsOneWidget);
      expect(find.text('Block Paolo'), findsOneWidget);

      await tester.tap(find.text('Hide this post'));
      await tester.pumpAndSettle();

      expect(friends.hidden, ['g1']);
      expect(find.text('Paolo Cruz'), findsNothing);
      expect(find.text('Bea Santos'), findsOneWidget);
      expect(analytics.names, contains(AnalyticsEvent.postHidden));
      semantics.dispose();
    });

    testWidgets('a failed hide puts the card back and says so', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final friends = communitiesFriends()
        ..moderationFailWith = const SocketException('no network');
      await openCommunity(tester, friends: friends);

      await tester.tap(more().first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hide this post'));
      await tester.pumpAndSettle();

      expect(find.text('Paolo Cruz'), findsOneWidget);
      expect(
        find.text('You’re offline. Connect and try again.'),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('⋯ › Report reports it and takes the card away', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final friends = communitiesFriends();
      await openCommunity(tester, friends: friends);

      await tester.tap(more().first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Report'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Spam'));
      await tester.pumpAndSettle();

      expect(friends.reports.single.$1, 'g1');
      expect(find.text('Paolo Cruz'), findsNothing);
      expect(
        find.text('Thanks for telling us. You won’t see this post again.'),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('⋯ › Block: confirm, then their posts go', (tester) async {
      final semantics = tester.ensureSemantics();
      final friends = communitiesFriends();
      final analytics = FakeAnalytics();
      await openCommunity(tester, friends: friends, analytics: analytics);

      await tester.tap(more().first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Block Paolo'));
      await tester.pumpAndSettle();
      expect(find.text('Block Paolo?'), findsOneWidget);
      final loads = friends.communityLoads;
      await tester.tap(find.widgetWithText(BakasButton, 'Block'));
      await tester.pumpAndSettle();

      expect(friends.blocks, [('paolo', true)]);
      expect(find.text('Paolo Cruz'), findsNothing);
      expect(find.text('Bea Santos'), findsOneWidget);
      expect(find.text('Paolo is blocked.'), findsOneWidget);
      expect(friends.communityLoads, greaterThan(loads));
      expect(analytics.names, contains(AnalyticsEvent.userBlocked));
      semantics.dispose();
    });

    testWidgets('a failed block puts their posts back', (tester) async {
      final semantics = tester.ensureSemantics();
      final friends = communitiesFriends()
        ..moderationFailWith = Exception('server says no');
      await openCommunity(tester, friends: friends);

      await tester.tap(more().first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Block Paolo'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(BakasButton, 'Block'));
      await tester.pumpAndSettle();

      expect(find.text('Paolo Cruz'), findsOneWidget);
      expect(find.text('Couldn’t do that. Try again.'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('Joined leaves: the posts go, EmptyCommunity says join', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final friends = communitiesFriends();
      final analytics = FakeAnalytics();
      await openCommunity(tester, friends: friends, analytics: analytics);

      await tester.tap(joinButton());
      await tester.pumpAndSettle();

      expect(friends.memberships, [('c-gym', false)]);
      expect(find.text('Paolo Cruz'), findsNothing);
      expect(find.text('1,203 MEMBERS · GYM'), findsOneWidget);
      expect(find.text('Join'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      expect(find.text('Nothing shared here yet'), findsOneWidget);
      expect(
        find.text(
          'When members share a check-in photo here, it shows up for '
          'everyone who joined. Join to share yours.',
        ),
        findsOneWidget,
      );
      expect(analytics.last(AnalyticsEvent.communityLeft), {
        'community': 'gym-rats-ph',
      });
      semantics.dispose();
    });

    testWidgets('a failed leave goes back and says so', (tester) async {
      final semantics = tester.ensureSemantics();
      final friends = communitiesFriends()
        ..joinFailWith = const SocketException('no network');
      await openCommunity(tester, friends: friends);

      await tester.tap(joinButton());
      await tester.pumpAndSettle();

      expect(find.text('Joined'), findsOneWidget);
      expect(find.text('Paolo Cruz'), findsOneWidget);
      expect(find.text('1,204 MEMBERS · GYM'), findsOneWidget);
      expect(
        find.text('You’re offline. Connect and try again.'),
        findsOneWidget,
      );
      semantics.dispose();
    });
  });

  group('EmptyCommunity', () {
    testWidgets('not joined: no posts, says join to share', (tester) async {
      final semantics = tester.ensureSemantics();
      await openCommunity(tester, slug: 'daily-readers');

      expect(find.text('Daily readers'), findsOneWidget);
      expect(find.text('842 MEMBERS · READ'), findsOneWidget);
      expect(find.text('Join'), findsOneWidget);
      expect(
        tester.getSemantics(joinButton()),
        matchesSemantics(
          label: 'Join',
          isButton: true,
          hasToggledState: true,
          hasTapAction: true,
        ),
      );
      // Members' posts aren't shown to others.
      expect(find.text('Bea Santos'), findsNothing);
      expect(find.text('Nothing shared here yet'), findsOneWidget);
      expect(
        find.text(
          'When members share a check-in photo here, it shows up for '
          'everyone who joined. Join to share yours.',
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('Join: the posts come in', (tester) async {
      final friends = communitiesFriends();
      final analytics = FakeAnalytics();
      await openCommunity(
        tester,
        slug: 'daily-readers',
        friends: friends,
        analytics: analytics,
      );

      await tester.tap(joinButton());
      await tester.pumpAndSettle();

      expect(friends.memberships, [('c-read', true)]);
      expect(find.text('Joined'), findsOneWidget);
      expect(find.text('843 MEMBERS · READ'), findsOneWidget);
      expect(find.text('Bea Santos'), findsOneWidget);
      expect(find.text('Nothing shared here yet'), findsNothing);
      expect(analytics.last(AnalyticsEvent.communityJoined), {
        'community': 'daily-readers',
      });
    });

    testWidgets('joined, nothing yet: be the first', (tester) async {
      await openCommunity(
        tester,
        slug: 'lakad-lang',
      );

      expect(find.text('Joined'), findsOneWidget);
      expect(find.text('Nothing shared here yet'), findsOneWidget);
      expect(
        find.text(
          'Be the first. When you check in with a photo, turn on sharing '
          'and pick Lakad lang.',
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('joining here updates Communities', (tester) async {
    await openCommunity(tester, slug: 'daily-readers');
    await tester.tap(joinButton());
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Communities'));
    await tester.pumpAndSettle();

    expect(find.byType(CommunitiesView), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Daily readers')).dy,
      lessThan(tester.getTopLeft(find.text('FIND MORE')).dy),
    );
  });

  testWidgets('Back returns to Friends', (tester) async {
    await openCommunity(tester);

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();

    expect(find.byType(CommunityScreen), findsNothing);
    expect(find.byType(FeedScreen), findsOneWidget);
  });

  testWidgets('an unknown community: not found, with Back', (tester) async {
    await openCommunity(tester, slug: 'nope');

    expect(find.text('This community isn’t here.'), findsOneWidget);
    expect(
      find.text('It may have been removed. Go back to see the others.'),
      findsOneWidget,
    );
    expect(find.text('Join'), findsNothing);

    await tester.tap(find.widgetWithText(BakasButton, 'Back'));
    await tester.pumpAndSettle();
    expect(find.byType(FeedScreen), findsOneWidget);
  });

  testWidgets('while loading, only Back', (tester) async {
    final friends = _SlowFriends();
    await openCommunity(tester, friends: friends);

    expect(find.bySemanticsLabel('Back'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    expect(find.text('Join'), findsNothing);

    friends.answer.complete(const CommunityPage(community: gymRats));
    await tester.pumpAndSettle();
    expect(find.text('Gym rats PH'), findsOneWidget);
  });

  group('errors', () {
    testWidgets('offline, with Try again', (tester) async {
      final friends = communitiesFriends()
        ..failWith = const SocketException('no network');
      await openCommunity(tester, friends: friends);

      expect(
        find.text('You’re offline. This community needs a connection.'),
        findsOneWidget,
      );
      expect(find.text('Gym rats PH'), findsNothing);

      friends.failWith = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text('Gym rats PH'), findsOneWidget);
      expect(find.text('Paolo Cruz'), findsOneWidget);
    });

    testWidgets('another failure', (tester) async {
      await openCommunity(
        tester,
        friends: communitiesFriends()..failWith = Exception('server'),
      );

      expect(find.text('Couldn’t load this community.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  testWidgets('pull to refresh loads posts shared since', (tester) async {
    final friends = communitiesFriends();
    await openCommunity(tester, slug: 'lakad-lang', friends: friends);
    expect(find.text('Nothing shared here yet'), findsOneWidget);

    friends.communityPosts['lakad-lang'] = [communityPost(id: 'l1')];
    await tester.fling(find.text('Lakad lang'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(find.text('Bea Santos'), findsOneWidget);
    expect(find.text('Nothing shared here yet'), findsNothing);
  });
}
