import 'package:bakas/app.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/router/stub_screen.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Expected location for every route, with sample path parameters.
const Map<AppRoute, String> _locations = {
  AppRoute.splash: '/splash',
  AppRoute.welcome: '/welcome',
  AppRoute.emailEntry: '/auth/email',
  AppRoute.emailCode: '/auth/email/code',
  AppRoute.authCallback: '/auth/callback',
  AppRoute.username: '/onboarding/username',
  AppRoute.firstHabit: '/onboarding/first-habit',
  AppRoute.firstSquare: '/onboarding/first-square',
  AppRoute.permissions: '/onboarding/permissions',
  AppRoute.home: '/',
  AppRoute.checkIn: '/habits/h1/check-in',
  AppRoute.camera: '/habits/h1/check-in/camera',
  AppRoute.voiceRecord: '/habits/h1/check-in/voice',
  AppRoute.checkInDone: '/habits/h1/check-in/done',
  AppRoute.streakBroken: '/habits/h1/streak-broken',
  AppRoute.createHabit: '/habits/new',
  AppRoute.habitDetail: '/habits/h1',
  AppRoute.editHabit: '/habits/h1/edit',
  AppRoute.memories: '/memories',
  AppRoute.timeDial: '/memories/time-dial',
  AppRoute.day: '/memories/2026-12-05',
  AppRoute.profile: '/profile',
  AppRoute.editProfile: '/profile/edit',
  AppRoute.settings: '/settings',
  AppRoute.deleteAccount: '/settings/delete-account',
  AppRoute.feed: '/feed',
  AppRoute.friendProfile: '/u/sainty',
};

const Map<String, String> _params = {
  RouteParams.habitId: 'h1',
  RouteParams.date: '2026-12-05',
  RouteParams.username: 'sainty',
};

void main() {
  late ProviderContainer container;
  late GoRouter router;

  Future<void> pumpApp(WidgetTester tester) async {
    container = ProviderContainer();
    addTearDown(container.dispose);
    router = container.read(appRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const BakasApp()),
    );
  }

  Finder stubFor(AppRoute route) => find.byWidgetPredicate(
    (widget) => widget is StubScreen && widget.route == route,
  );

  group('appRouter', () {
    testWidgets('starts on home', (tester) async {
      await pumpApp(tester);

      expect(find.byType(HomeScreen), findsOneWidget);
    });

    test('every AppRoute has a location', () {
      expect(_locations.keys, unorderedEquals(AppRoute.values));
    });

    testWidgets('named locations match the expected paths', (tester) async {
      await pumpApp(tester);

      for (final MapEntry(key: route, value: location) in _locations.entries) {
        final params = {
          for (final MapEntry(:key, :value) in _params.entries)
            if (location.contains(value)) key: value,
        };
        expect(
          router.namedLocation(route.name, pathParameters: params),
          location,
          reason: route.name,
        );
      }
    });

    testWidgets('every location opens its screen', (tester) async {
      await pumpApp(tester);

      for (final MapEntry(key: route, value: location) in _locations.entries) {
        router.go(location);
        await tester.pumpAndSettle();

        expect(
          route == AppRoute.home ? find.byType(HomeScreen) : stubFor(route),
          findsOneWidget,
          reason: location,
        );
      }
    });

    testWidgets('passes path parameters through', (tester) async {
      await pumpApp(tester);

      router.go('/habits/h1/check-in/done');
      await tester.pumpAndSettle();

      final state = router.routerDelegate.currentConfiguration;
      expect(state.pathParameters[RouteParams.habitId], 'h1');
      expect(stubFor(AppRoute.checkInDone), findsOneWidget);
    });

    testWidgets('time-dial is not read as a date', (tester) async {
      await pumpApp(tester);

      router.go('/memories/time-dial');
      await tester.pumpAndSettle();
      expect(stubFor(AppRoute.timeDial), findsOneWidget);

      router.go('/memories/2026-12-05');
      await tester.pumpAndSettle();
      expect(stubFor(AppRoute.day), findsOneWidget);
    });

    testWidgets('back goes to the parent screen', (tester) async {
      await pumpApp(tester);

      router.go('/habits/h1/check-in/camera');
      await tester.pumpAndSettle();
      expect(stubFor(AppRoute.camera), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(stubFor(AppRoute.checkIn), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(stubFor(AppRoute.habitDetail), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('unknown locations go home', (tester) async {
      await pumpApp(tester);

      router.go('/does-not-exist');
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });
}
