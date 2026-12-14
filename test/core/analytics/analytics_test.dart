import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/analytics/crash_reports.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_analytics.dart';
import '../../helpers/fake_auth_repository.dart';
import '../../helpers/pump_app.dart';
import '../db/test_database.dart';

void main() {
  late AppDatabase db;
  late FakeAnalytics analytics;

  setUp(() {
    db = openTestDatabase();
    analytics = FakeAnalytics();
    crashReportsEnabled = true;
  });

  Future<void> pump(
    WidgetTester tester, {
    FakeAuthRepository? auth,
    String? location,
  }) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      database: db,
      auth: auth,
      analytics: analytics,
    );
    if (location != null) {
      container.read(appRouterProvider).go(location);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
    }
  }

  group('sharing anonymous usage', () {
    testWidgets('is on by default and knows the account', (tester) async {
      await pump(tester);

      expect(analytics.enabled, isTrue);
      expect(analytics.identified, contains('u1'));
      expect(crashReportsEnabled, isTrue);
    });

    testWidgets('turned off, it stops analytics and crash reports', (
      tester,
    ) async {
      await pump(tester, location: '/profile/settings');
      expect(find.text('Share anonymous usage'), findsOneWidget);
      expect(
        find.text(
          'Helps make Bakas better. Never your notes, photos or moods.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.byType(Switch).last);
      await tester.pumpAndSettle();

      expect(analytics.enabled, isFalse);
      expect(crashReportsEnabled, isFalse);
      final stored = await tester.runAsync(
        () => db.settingsDao.watchValue(SettingsKeys.analyticsEnabled).first,
      );
      expect(stored, 'false');
    });

    testWidgets('signing out forgets the account', (tester) async {
      final auth = FakeAuthRepository(signedInStatus);
      await pump(tester, auth: auth);

      auth.emit(const AuthStatus.signedOut());
      await tester.pumpAndSettle();

      expect(analytics.resets, 1);
    });
  });

  group('events', () {
    late String run;

    setUp(() async {
      run = await db.habitsDao.createHabit(
        userId: 'u1',
        name: 'Morning run',
        icon: 'move',
        color: HabitColor.coral.hex,
      );
    });

    testWidgets('a quick check-in from Home', (tester) async {
      await pump(tester);

      await tester.tap(find.bySemanticsLabel('Mark Morning run done'));
      await tester.pumpAndSettle();

      expect(analytics.names, contains(AnalyticsEvent.checkedIn));
      expect(analytics.last(AnalyticsEvent.checkedIn), {
        'quick': true,
        'has_photo': false,
        'has_note': false,
        'has_mood': false,
      });
    });

    testWidgets('opening a day and the time-dial', (tester) async {
      await pump(tester, location: '/memories/2026-12-05');
      expect(analytics.names, contains(AnalyticsEvent.dayOpened));

      await pump(tester, location: '/memories/time-dial');
      expect(analytics.names, contains(AnalyticsEvent.timeDialUsed));
      expect(run, isNotEmpty);
    });

    testWidgets('never carries what was typed', (tester) async {
      await pump(tester);
      await tester.tap(find.bySemanticsLabel('Mark Morning run done'));
      await tester.pumpAndSettle();

      for (final (_, properties) in analytics.events) {
        for (final value in properties.values) {
          expect(value, anyOf(isA<bool>(), isA<num>()));
        }
      }
    });
  });
}
