import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/auth/domain/auth_status.dart';
import 'package:bakas/features/profile/presentation/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/fake_notifications.dart';
import '../../../helpers/pump_app.dart';

// The test clock is Sunday 6 Dec 2026, noon (pump_app).

void main() {
  late AppDatabase db;
  late FakeNotifications notifications;

  setUp(() {
    db = openTestDatabase();
    notifications = FakeNotifications();
  });

  Future<void> remindAt(String time) async {
    await db.settingsDao.setValue(SettingsKeys.reminderEnabled, 'true');
    await db.settingsDao.setValue(SettingsKeys.reminderTime, time);
  }

  Future<void> pump(WidgetTester tester, {FakeAuthRepository? auth}) =>
      pumpBakasApp(
        tester,
        database: db,
        auth: auth,
        notifications: notifications,
      );

  group('scheduling', () {
    testWidgets('nothing while the reminder is off', (tester) async {
      await pump(tester);

      expect(notifications.scheduled, isEmpty);
    });

    testWidgets('a week of reminders at the chosen time', (tester) async {
      await remindAt('20:30');
      await pump(tester);

      expect(notifications.scheduled, hasLength(7));
      expect(notifications.scheduled.first, DateTime(2026, 12, 6, 20, 30));
      expect(notifications.title, 'Bakas');
      expect(
        notifications.body,
        'Leave today’s bakas. One tap is enough.',
      );
    });

    testWidgets('skips today once something is checked in', (tester) async {
      await remindAt('20:30');
      final habit = await db.habitsDao.createHabit(
        userId: 'u1',
        name: 'Morning run',
        icon: 'move',
        color: HabitColor.coral.hex,
      );
      await pump(tester);
      expect(notifications.scheduled.first, DateTime(2026, 12, 6, 20, 30));

      await tester.runAsync(
        () => db.checkInsDao.checkIn(
          habitId: habit,
          userId: 'u1',
          date: LocalDate.parse('2026-12-06'),
        ),
      );
      await tester.pumpAndSettle();

      expect(notifications.scheduled.first, DateTime(2026, 12, 7, 20, 30));
    });

    testWidgets('signing out cancels them', (tester) async {
      await remindAt('20:30');
      final auth = FakeAuthRepository(signedInStatus);
      await pump(tester, auth: auth);
      expect(notifications.scheduled, isNotEmpty);

      auth.emit(const AuthStatus.signedOut());
      await tester.pumpAndSettle();

      expect(notifications.scheduled, isEmpty);
    });
  });

  group('Settings', () {
    Future<void> openSettings(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(1170, 2532)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final container = await pumpBakasApp(
        tester,
        database: db,
        notifications: notifications,
      );
      container.read(appRouterProvider).go('/profile/settings');
      await tester.pumpAndSettle();
    }

    final reminderSwitch = find.descendant(
      of: find.byType(DailyReminderRow),
      matching: find.byType(Switch),
    );

    bool switchOn(WidgetTester tester) =>
        tester.widget<Switch>(reminderSwitch).value;

    testWidgets('shows the reminder off, at 6:00 AM', (tester) async {
      await openSettings(tester);

      expect(find.text('REMINDERS'), findsOneWidget);
      expect(find.text('Daily reminder'), findsOneWidget);
      expect(find.text('6:00 AM'), findsOneWidget);
      expect(switchOn(tester), isFalse);
    });

    testWidgets('turning it on asks the phone, then schedules', (
      tester,
    ) async {
      await openSettings(tester);

      await tester.tap(reminderSwitch);
      await tester.pumpAndSettle();

      expect(notifications.permissionRequests, 1);
      expect(switchOn(tester), isTrue);
      expect(notifications.scheduled.first, DateTime(2026, 12, 7, 6));
    });

    testWidgets('if the phone says no, it stays off and says why', (
      tester,
    ) async {
      notifications.allow = false;
      await openSettings(tester);

      await tester.tap(reminderSwitch);
      await tester.pumpAndSettle();

      expect(switchOn(tester), isFalse);
      expect(
        find.text('Notifications are off for Bakas. Turn them on in Settings.'),
        findsOneWidget,
      );
      expect(notifications.scheduled, isEmpty);
    });

    testWidgets('tapping the row changes the time', (tester) async {
      await remindAt('06:00');
      await openSettings(tester);

      await tester.tap(find.text('Daily reminder'));
      await tester.pumpAndSettle();
      expect(find.byType(TimePickerDialog), findsOneWidget);

      // Switch to typing, set 8:30 PM.
      await tester.tap(find.byIcon(Icons.keyboard_outlined));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(TimePickerDialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.at(0), '8');
      await tester.enterText(fields.at(1), '30');
      await tester.tap(find.text('PM'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.text('8:30 PM'), findsOneWidget);
      expect(notifications.scheduled.first, DateTime(2026, 12, 6, 20, 30));
    });
  });
}
