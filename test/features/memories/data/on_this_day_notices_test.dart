import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/profile/presentation/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_analytics.dart';
import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/fake_notifications.dart';
import '../../../helpers/pump_app.dart';

// The test clock is Sunday 6 Dec 2026, noon (pump_app).

void main() {
  late AppDatabase db;
  late FakeNotifications phone;
  late FakeAuthRepository auth;
  late FakeAnalytics analytics;
  late String habit;

  setUp(() async {
    db = openTestDatabase();
    phone = FakeNotifications();
    auth = FakeAuthRepository(signedInStatus);
    analytics = FakeAnalytics();
    habit = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Secret habit',
      icon: 'move',
      color: HabitColor.coral.hex,
    );
  });

  Future<void> checkIn(String iso, {String? note, Mood? mood}) =>
      db.checkInsDao.checkIn(
        habitId: habit,
        userId: 'u1',
        date: LocalDate.parse(iso),
        note: note,
        mood: mood,
      );

  Future<void> set(String key, String value) =>
      db.settingsDao.setValue(key, value);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }
  }

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    String location = '/',
    bool splash = false,
  }) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      database: db,
      auth: auth,
      notifications: phone,
      analytics: analytics,
      splash: splash,
      settle: !splash,
    );
    if (location != '/') container.read(appRouterProvider).go(location);
    await settle(tester);
    return container;
  }

  String path(ProviderContainer container) =>
      container.read(appRouterProvider).state.uri.path;

  group('past days', () {
    test(
      'photos and notes are keepsakes; Rough comes from both moods',
      () async {
        await checkIn('2025-12-07');
        await checkIn('2025-12-08', note: 'Ran');
        await checkIn('2025-12-09', note: '  ', mood: Mood.rough);
        await checkIn('2025-12-10', mood: Mood.meh);
        await db.dayEntriesDao.saveEntry(
          userId: 'u1',
          date: LocalDate.parse('2025-12-10'),
          mood: Mood.rough,
        );
        await db.importedPhotosDao.addAll('u1', [
          (photoPath: 'photos/a.jpg', takenAt: DateTime(2020, 12, 11, 8)),
        ], newId: () => 'a');
        await db.importedPhotosDao.addAll('someone', [
          (photoPath: 'photos/b.jpg', takenAt: DateTime(2020, 12, 12, 8)),
        ], newId: () => 'b');

        expect(await db.checkInsDao.watchPastDays('u1').first, {
          '2025-12-07': (keepsake: false, rough: false),
          '2025-12-08': (keepsake: true, rough: false),
          '2025-12-09': (keepsake: false, rough: true),
          '2025-12-10': (keepsake: false, rough: true),
          '2020-12-11': (keepsake: true, rough: false),
        });
      },
    );
  });

  group('scheduling', () {
    testWidgets('nothing while off', (tester) async {
      await checkIn('2025-12-08');
      await pump(tester);
      expect(phone.memories, isEmpty);
      expect(phone.memoryReplacements, 0);
    });

    testWidgets('on: says when, never what', (tester) async {
      await checkIn('2024-12-08', note: 'Secret note');
      await checkIn('2025-12-07');
      await checkIn('2026-11-10', note: 'Secret note');
      await set(SettingsKeys.onThisDay, 'true');
      await pump(tester);

      expect(phone.memoriesTitle, 'On this day');
      expect(
        [for (final m in phone.memories) (m.at, m.day.iso, m.body)],
        [
          (
            DateTime(2026, 12, 7, 9),
            '2025-12-07',
            'A year ago today, you left a bakas. Step back in.',
          ),
          (
            DateTime(2026, 12, 8, 9),
            '2024-12-08',
            '2 years ago today, you left a bakas. Step back in.',
          ),
          (
            DateTime(2026, 12, 10, 9),
            '2026-11-10',
            'A month ago today, you left a bakas. Step back in.',
          ),
        ],
      );
    });

    testWidgets('in the language of the app', (tester) async {
      await checkIn('2025-12-07');
      await set(SettingsKeys.onThisDay, 'true');
      await set(SettingsKeys.language, 'fil');
      await pump(tester);
      expect(phone.memoriesTitle, 'Sa araw na ito');
    });

    testWidgets('follows changes, and only then', (tester) async {
      await checkIn('2025-12-07');
      await set(SettingsKeys.onThisDay, 'true');
      await pump(tester);
      expect(phone.memoryReplacements, 1);

      // Another check-in today changes nothing ahead.
      await tester.runAsync(() => checkIn('2026-12-06'));
      await settle(tester);
      expect(phone.memoryReplacements, 1);

      await tester.runAsync(() => checkIn('2025-12-07', mood: Mood.rough));
      await settle(tester);
      expect(phone.memories, isEmpty);
    });

    testWidgets('remembers the last "a month ago"', (tester) async {
      await set(SettingsKeys.onThisDayMonthNotices, '2026-12-05,2026-12-12');
      await checkIn('2026-11-08', note: 'Too soon');
      await checkIn('2026-11-13', note: 'Fine');
      await set(SettingsKeys.onThisDay, 'true');
      await pump(tester);
      expect(phone.memories.single.day.iso, '2026-11-13');
      expect(
        await tester.runAsync(
          () => db.settingsDao
              .watchValue(SettingsKeys.onThisDayMonthNotices)
              .first,
        ),
        '2026-12-05,2026-12-13',
      );
    });

    testWidgets('signing out cancels them', (tester) async {
      await checkIn('2025-12-07');
      await set(SettingsKeys.onThisDay, 'true');
      await pump(tester);
      expect(phone.memories, hasLength(1));
      await auth.signOut();
      await settle(tester);
      expect(phone.memories, isEmpty);
    });
  });

  group('Settings', () {
    final toggle = find.descendant(
      of: find.byType(OnThisDayRow),
      matching: find.byType(Switch),
    );

    testWidgets('on asks the phone; off cancels', (tester) async {
      await checkIn('2025-12-07');
      await pump(tester, location: '/profile/settings');
      expect(tester.widget<Switch>(toggle).value, isFalse);

      await tester.tap(toggle);
      await settle(tester);
      expect(phone.permissionRequests, 1);
      expect(phone.memories, hasLength(1));
      expect(analytics.names, contains(AnalyticsEvent.onThisDayTurnedOn));

      await tester.tap(toggle);
      await settle(tester);
      expect(phone.memories, isEmpty);
    });

    testWidgets('stays off when the phone says no', (tester) async {
      phone.allow = false;
      await pump(tester, location: '/profile/settings');
      await tester.tap(toggle);
      await settle(tester);
      expect(tester.widget<Switch>(toggle).value, isFalse);
      expect(
        find.text('Notifications are off for Bakas. Turn them on in Settings.'),
        findsOneWidget,
      );
    });
  });

  group('the one-time offer', () {
    const message =
        'Bakas will tell you when there’s a day to step back into. '
        'Change it in Settings.';

    Future<void> openCard(WidgetTester tester, ProviderContainer c) async {
      await tester.tap(find.textContaining('Dec 6, 2025.'));
      await settle(tester);
      expect(path(c), '/memories/2025-12-06');
    }

    setUp(() => checkIn('2025-12-06', note: 'First 5K'));

    testWidgets('comes back in Memories, once', (tester) async {
      final container = await pump(tester, location: '/memories');
      await openCard(tester, container);
      expect(phone.permissionRequests, 0);

      container.read(appRouterProvider).go('/memories');
      await settle(tester);
      expect(phone.permissionRequests, 1);
      expect(find.text(message), findsOneWidget);

      await openCard(tester, container);
      container.read(appRouterProvider).go('/memories');
      await settle(tester);
      expect(phone.permissionRequests, 1);
    });

    testWidgets('a no is final, and says nothing', (tester) async {
      phone.allow = false;
      final container = await pump(tester, location: '/memories');
      for (var i = 0; i < 2; i++) {
        await openCard(tester, container);
        container.read(appRouterProvider).go('/memories');
        await settle(tester);
      }
      expect(phone.permissionRequests, 1);
      expect(find.text(message), findsNothing);
    });

    testWidgets('not after choosing in Settings', (tester) async {
      await set(SettingsKeys.onThisDay, 'false');
      final container = await pump(tester, location: '/memories');
      await openCard(tester, container);
      container.read(appRouterProvider).go('/memories');
      await settle(tester);
      expect(phone.permissionRequests, 0);
    });
  });

  group('a tap', () {
    testWidgets('opens the day', (tester) async {
      final container = await pump(tester);
      phone.tapMemory('2025-12-06');
      await tester.pumpAndSettle();
      expect(path(container), '/memories/2025-12-06');
    });

    testWidgets('never closes a check-in', (tester) async {
      final container = await pump(tester, location: '/check-in');
      phone.tapMemory('2025-12-06');
      await tester.pumpAndSettle();
      expect(path(container), '/check-in');
    });

    testWidgets('that starts the app waits for Splash', (tester) async {
      phone = FakeNotifications(openedWith: LocalDate.parse('2025-12-06'));
      final container = await pump(tester, splash: true);
      await tester.pumpAndSettle();
      expect(path(container), '/memories/2025-12-06');
    });
  });
}
