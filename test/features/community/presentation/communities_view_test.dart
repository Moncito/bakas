import 'dart:async';
import 'dart:io';
import 'dart:ui' show SemanticsRole;

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/community/data/communities_providers.dart';
import 'package:bakas/features/community/domain/community.dart';
import 'package:bakas/features/community/presentation/communities_view.dart';
import 'package:bakas/features/community/presentation/community_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../helpers/fake_analytics.dart';
import '../../../helpers/fake_friends_repository.dart';
import '../../../helpers/pump_app.dart';
import 'community_fixtures.dart';

/// Answers only when [answer] completes: until then Communities is
/// loading.
class _SlowFriends extends FakeFriendsRepository {
  final Completer<List<Community>> answer = Completer();

  @override
  Future<List<Community>> communities({required String viewerId}) =>
      answer.future;
}

void main() {
  late ProviderContainer container;
  late GoRouter router;

  Future<void> openFriends(
    WidgetTester tester, {
    FakeFriendsRepository? friends,
    FakeAnalytics? analytics,
  }) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    container = await pumpBakasApp(
      tester,
      friends: friends ?? communitiesFriends(),
      analytics: analytics,
    );
    router = container.read(appRouterProvider)..go('/feed');
    await tester.pumpAndSettle();
  }

  Future<void> openCommunities(
    WidgetTester tester, {
    FakeFriendsRepository? friends,
    FakeAnalytics? analytics,
  }) async {
    await openFriends(tester, friends: friends, analytics: analytics);
    await tester.tap(find.text('Communities'));
    await tester.pumpAndSettle();
  }

  Finder tab(String label) => find.byWidgetPredicate(
    (w) =>
        w is Semantics &&
        w.properties.role == SemanticsRole.tab &&
        w.properties.label == label,
  );

  group('Following · Communities', () {
    testWidgets('starts on Following, as tabs', (tester) async {
      final semantics = tester.ensureSemantics();
      await openFriends(tester);

      expect(find.text('Following'), findsOneWidget);
      expect(find.text('Communities'), findsOneWidget);
      expect(find.byType(CommunitiesView), findsNothing);
      expect(find.text('Habits are easier sabay.'), findsOneWidget);
      expect(
        tester.getSemantics(tab('Following')),
        matchesSemantics(
          label: 'Following',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(tab('Communities')),
        matchesSemantics(
          label: 'Communities',
          isButton: true,
          hasSelectedState: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('Communities shows the list, Following the feed again', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await openCommunities(tester);

      expect(find.byType(CommunitiesView), findsOneWidget);
      expect(find.text('Habits are easier sabay.'), findsNothing);
      expect(
        tester.getSemantics(tab('Communities')),
        matchesSemantics(
          label: 'Communities',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          hasTapAction: true,
        ),
      );
      // Communities has nothing else that finds friends.
      expect(find.bySemanticsLabel('Find friends'), findsOneWidget);

      await tester.tap(find.text('Following'));
      await tester.pumpAndSettle();

      expect(find.byType(CommunitiesView), findsNothing);
      expect(find.text('Habits are easier sabay.'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('stays on Communities after visiting another tab', (
      tester,
    ) async {
      await openCommunities(tester);

      router.go('/');
      await tester.pumpAndSettle();
      expect(find.byType(CommunitiesView), findsNothing);

      router.go('/feed');
      await tester.pumpAndSettle();
      expect(find.byType(CommunitiesView), findsOneWidget);
      expect(
        container.read(friendsSectionProvider),
        FriendsSection.communities,
      );
    });
  });

  testWidgets('while loading, only the title and switch', (tester) async {
    final friends = _SlowFriends();
    await openCommunities(tester, friends: friends);

    expect(find.text('YOUR COMMUNITIES'), findsNothing);
    expect(find.text('Try again'), findsNothing);

    friends.answer.complete(const [gymRats]);
    await tester.pumpAndSettle();
    expect(find.text('Gym rats PH'), findsOneWidget);
  });

  group('errors', () {
    testWidgets('offline, with Try again', (tester) async {
      final friends = communitiesFriends()
        ..failWith = const SocketException('no network');
      await openCommunities(tester, friends: friends);

      expect(
        find.text('You’re offline. Communities need a connection.'),
        findsOneWidget,
      );
      expect(find.text('Gym rats PH'), findsNothing);

      friends.failWith = null;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text('Gym rats PH'), findsOneWidget);
      expect(find.textContaining('offline'), findsNothing);
    });

    testWidgets('another failure', (tester) async {
      await openCommunities(
        tester,
        friends: communitiesFriends()..failWith = Exception('server'),
      );

      expect(find.text('Couldn’t load communities.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  group('list', () {
    testWidgets('joined ones first, then the rest to find', (tester) async {
      final semantics = tester.ensureSemantics();
      await openCommunities(tester);

      expect(find.text('YOUR COMMUNITIES'), findsOneWidget);
      expect(find.text('FIND MORE'), findsOneWidget);
      expect(find.text('1,204 MEMBERS · GYM'), findsOneWidget);
      expect(find.text('356 MEMBERS · WALK'), findsOneWidget);
      expect(find.text('842 MEMBERS · READ'), findsOneWidget);
      expect(find.text('1,067 MEMBERS · RUN'), findsOneWidget);

      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Gym rats PH'), lessThan(top('Lakad lang')));
      expect(top('Lakad lang'), lessThan(top('FIND MORE')));
      expect(top('FIND MORE'), lessThan(top('Daily readers')));
      expect(top('Daily readers'), lessThan(top('Morning runners')));

      // Joined ones open; the others also have Join.
      expect(find.bySemanticsLabel('Join Daily readers'), findsOneWidget);
      expect(find.bySemanticsLabel('Join Morning runners'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Gym rats PH')), findsOneWidget);
      expect(find.text('Join'), findsNWidgets(2));
      semantics.dispose();
    });

    testWidgets('one member: MEMBER', (tester) async {
      await openCommunities(
        tester,
        friends: communitiesFriends(
          communities: [
            const Community(
              id: 'c1',
              slug: 'one',
              name: 'Solo',
              description: '',
              topic: 'study',
              color: '#E8472A',
              memberCount: 1,
            ),
          ],
        ),
      );

      expect(find.text('1 MEMBER · STUDY'), findsOneWidget);
    });

    testWidgets('none joined: only Find more', (tester) async {
      await openCommunities(
        tester,
        friends: communitiesFriends(
          communities: const [dailyReaders, morningRunners],
        ),
      );

      expect(find.text('YOUR COMMUNITIES'), findsNothing);
      expect(find.text('FIND MORE'), findsOneWidget);
      expect(find.text('Daily readers'), findsOneWidget);
    });

    testWidgets('a joined community opens its page', (tester) async {
      await openCommunities(tester);

      await tester.tap(find.text('Gym rats PH'));
      await tester.pumpAndSettle();

      expect(find.byType(CommunityScreen), findsOneWidget);
      expect(
        tester.widget<CommunityScreen>(find.byType(CommunityScreen)).slug,
        'gym-rats-ph',
      );
    });

    testWidgets('one to find opens its page too', (tester) async {
      await openCommunities(tester);

      await tester.tap(find.text('Daily readers'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<CommunityScreen>(find.byType(CommunityScreen)).slug,
        'daily-readers',
      );
    });
  });

  group('Join', () {
    testWidgets('joins at once and stays in Find more', (tester) async {
      final semantics = tester.ensureSemantics();
      final friends = communitiesFriends();
      final analytics = FakeAnalytics();
      await openCommunities(tester, friends: friends, analytics: analytics);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Join Daily readers')),
        matchesSemantics(
          label: 'Join Daily readers',
          isButton: true,
          hasToggledState: true,
          hasTapAction: true,
        ),
      );

      await tester.tap(find.bySemanticsLabel('Join Daily readers'));
      await tester.pumpAndSettle();

      expect(friends.memberships, [('c-read', true)]);
      expect(find.text('843 MEMBERS · READ'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Leave Daily readers')),
        matchesSemantics(
          label: 'Leave Daily readers',
          isButton: true,
          hasToggledState: true,
          isToggled: true,
          hasTapAction: true,
        ),
      );
      expect(find.text('Joined'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('FIND MORE')).dy,
        lessThan(tester.getTopLeft(find.text('Daily readers')).dy),
      );
      expect(analytics.last(AnalyticsEvent.communityJoined), {
        'community': 'daily-readers',
      });
      semantics.dispose();
    });

    testWidgets('Joined again leaves', (tester) async {
      final friends = communitiesFriends();
      final analytics = FakeAnalytics();
      await openCommunities(tester, friends: friends, analytics: analytics);

      await tester.tap(find.bySemanticsLabel('Join Daily readers'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Leave Daily readers'));
      await tester.pumpAndSettle();

      expect(friends.memberships, [('c-read', true), ('c-read', false)]);
      expect(find.text('842 MEMBERS · READ'), findsOneWidget);
      expect(find.text('Joined'), findsNothing);
      expect(analytics.names, contains(AnalyticsEvent.communityLeft));
    });

    testWidgets('a refresh moves it to Your communities', (tester) async {
      final friends = communitiesFriends();
      await openCommunities(tester, friends: friends);

      await tester.tap(find.bySemanticsLabel('Join Daily readers'));
      await tester.pumpAndSettle();
      await tester.fling(
        find.text('YOUR COMMUNITIES'),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();

      expect(
        tester.getTopLeft(find.text('Daily readers')).dy,
        lessThan(tester.getTopLeft(find.text('FIND MORE')).dy),
      );
      expect(find.text('Joined'), findsNothing);
    });

    testWidgets('a failed join goes back and says so', (tester) async {
      final semantics = tester.ensureSemantics();
      final friends = communitiesFriends()
        ..joinFailWith = const SocketException('no network');
      final analytics = FakeAnalytics();
      await openCommunities(tester, friends: friends, analytics: analytics);

      await tester.tap(find.bySemanticsLabel('Join Daily readers'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Join Daily readers'), findsOneWidget);
      expect(find.text('842 MEMBERS · READ'), findsOneWidget);
      expect(find.text('Joined'), findsNothing);
      expect(
        find.text('You’re offline. Connect and try again.'),
        findsOneWidget,
      );
      expect(analytics.names, isNot(contains(AnalyticsEvent.communityJoined)));
      semantics.dispose();
    });

    testWidgets('another failure', (tester) async {
      final friends = communitiesFriends()
        ..joinFailWith = Exception('server says no');
      await openCommunities(tester, friends: friends);

      await tester.tap(find.text('Join').first);
      await tester.pumpAndSettle();

      expect(find.text('Couldn’t do that. Try again.'), findsOneWidget);
      expect(find.text('Join'), findsNWidgets(2));
    });
  });
}
