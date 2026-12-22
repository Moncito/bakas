import 'dart:convert';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/fake_home_widget.dart';
import '../../../helpers/pump_app.dart';

// The test clock is Sunday 6 Dec 2026, noon (pump_app).

void main() {
  late AppDatabase db;
  late FakeHomeWidget widget;
  late String run;

  setUp(() async {
    db = openTestDatabase();
    widget = FakeHomeWidget();
    run = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Therapy',
      icon: 'move',
      color: HabitColor.coral.hex,
      now: DateTime(2026),
    );
  });

  Map<String, dynamic> shown() =>
      jsonDecode(widget.shown.last) as Map<String, dynamic>;
  Map<String, dynamic> today() =>
      (shown()['days'] as List).first as Map<String, dynamic>;

  Future<void> checkIn() => db.checkInsDao.checkIn(
    habitId: run,
    userId: 'u1',
    date: LocalDate.parse('2026-12-06'),
    note: 'Private words',
    now: DateTime(2026, 12, 6, 12),
  );

  testWidgets('follows a check-in, without names or notes', (tester) async {
    await pumpBakasApp(tester, database: db, homeWidget: widget);
    expect(shown()['message'], 'Leave your first bakas');

    await tester.runAsync(checkIn);
    await tester.pumpAndSettle();

    expect(shown()['message'], isNull);
    expect(today()['streak'], '1');
    expect(today()['done'], '1 of 1 done today');
    expect(widget.midnights.first, DateTime(2026, 12, 7));
    expect(widget.shown.join(), isNot(contains('Therapy')));
    expect(widget.shown.join(), isNot(contains('Private')));
  });

  testWidgets('follows a check-in on a new day the app woke up to', (
    tester,
  ) async {
    await checkIn();
    var now = DateTime(2026, 12, 6, 12);
    await pumpBakasApp(
      tester,
      database: db,
      homeWidget: widget,
      clock: () => now,
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    now = DateTime(2026, 12, 7, 9);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(today()['date'], '2026-12-07');

    await tester.runAsync(
      () => db.checkInsDao.checkIn(
        habitId: run,
        userId: 'u1',
        date: LocalDate.parse('2026-12-07'),
        now: now,
      ),
    );
    await tester.pumpAndSettle();
    expect(today()['streak'], '2');
    expect(today()['done'], '1 of 1 done today');
  });

  testWidgets('is emptied by signing out', (tester) async {
    await checkIn();
    final auth = FakeAuthRepository(signedInStatus);
    await pumpBakasApp(tester, database: db, auth: auth, homeWidget: widget);
    expect(today()['streak'], '1');

    await auth.signOut();
    await tester.pumpAndSettle();

    expect(shown()['days'], isEmpty);
  });

  testWidgets('speaks Filipino with the app', (tester) async {
    await checkIn();
    await db.settingsDao.setValue('language', 'fil');
    await pumpBakasApp(tester, database: db, homeWidget: widget);

    expect(today()['streakLabel'], 'araw na sunod-sunod');
    expect(today()['done'], '1 sa 1 ang tapos ngayon');
  });

  testWidgets('a tap opens Today, but never closes a check-in', (tester) async {
    final container = await pumpBakasApp(
      tester,
      database: db,
      homeWidget: widget,
    );
    final router = container.read(appRouterProvider)..go('/memories');
    await tester.pumpAndSettle();
    widget.tap();
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/');

    router.go('/check-in');
    await tester.pumpAndSettle();
    widget.tap();
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/check-in');
    expect(find.byType(EditableText), findsWidgets);
  });
}
