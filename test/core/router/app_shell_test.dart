import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/router/stub_screen.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:bakas/features/memories/presentation/day_screen.dart';
import 'package:bakas/features/memories/presentation/memories_screen.dart';
import 'package:bakas/features/profile/presentation/profile_screen.dart';
import 'package:bakas/shared/widgets/bakas_tab_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/pump_app.dart';

void main() {
  late GoRouter router;

  Future<void> pumpApp(WidgetTester tester, {Locale? locale}) async {
    final container = await pumpBakasApp(tester, locale: locale);
    router = container.read(appRouterProvider);
  }

  Finder stubFor(AppRoute route) => find.byWidgetPredicate(
    (widget) => widget is StubScreen && widget.route == route,
  );

  Future<void> go(WidgetTester tester, String location) async {
    router.go(location);
    await tester.pumpAndSettle();
  }

  group('Tab shell', () {
    testWidgets('shows the tab bar with Today, Memories, Friends, You', (
      tester,
    ) async {
      await pumpApp(tester);

      expect(find.byType(BakasTabBar), findsOneWidget);
      for (final label in ['Today', 'Memories', 'Friends', 'You']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('tapping a tab opens it', (tester) async {
      await pumpApp(tester);

      await tester.tap(find.text('Memories'));
      await tester.pumpAndSettle();
      expect(find.byType(MemoriesScreen), findsOneWidget);

      await tester.tap(find.text('Friends'));
      await tester.pumpAndSettle();
      expect(stubFor(AppRoute.feed), findsOneWidget);

      await tester.tap(find.text('You'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);

      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('marks only the open tab as selected', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(tester);
      await go(tester, '/memories');

      expect(
        tester.getSemantics(
          find.descendant(
            of: find.byType(BakasTabBar),
            matching: find.text('Memories'),
          ),
        ),
        matchesSemantics(
          label: 'Memories',
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
        ),
      );
      expect(
        tester.getSemantics(find.text('Today')),
        matchesSemantics(
          label: 'Today',
          isButton: true,
          hasSelectedState: true,
          hasTapAction: true,
          hasFocusAction: true,
          isFocusable: true,
        ),
      );
      semantics.dispose();
    });

    testWidgets('only the four tab screens show the bar', (tester) async {
      await pumpApp(tester);

      for (final location in ['/', '/memories', '/feed', '/profile']) {
        await go(tester, location);
        expect(find.byType(BakasTabBar), findsOneWidget, reason: location);
      }

      for (final location in [
        '/check-in',
        '/habits/new',
        '/habits/h1',
        '/memories/2026-12-05',
        '/memories/time-dial',
        '/feed/u/sainty',
        '/profile/settings',
        '/profile/edit',
      ]) {
        await go(tester, location);
        expect(
          find.byType(BakasTabBar).hitTestable(),
          findsNothing,
          reason: location,
        );
      }
    });

    testWidgets('a detail screen goes back to the tab it came from', (
      tester,
    ) async {
      await pumpApp(tester);
      await go(tester, '/memories/2026-12-05');
      expect(find.byType(DayScreen), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();

      expect(find.byType(MemoriesScreen), findsOneWidget);
      expect(find.byType(BakasTabBar), findsOneWidget);
    });

    testWidgets('tabs are labelled in Filipino', (tester) async {
      await pumpApp(tester, locale: const Locale('fil'));

      for (final label in ['Ngayon', 'Alaala', 'Barkada', 'Ikaw']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });
  });
}
