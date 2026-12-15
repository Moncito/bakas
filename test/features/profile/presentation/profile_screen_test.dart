import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/profile/presentation/profile_screen.dart';
import 'package:bakas/features/profile/presentation/settings_screen.dart';
import 'package:bakas/shared/widgets/profile_square.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/pump_app.dart';

// The test clock is Sunday 6 Dec 2026, noon (pump_app).

void main() {
  late AppDatabase db;
  late String run;

  setUp(() async {
    db = openTestDatabase();
    run = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Morning run',
      icon: 'move',
      color: HabitColor.coral.hex,
    );
  });

  Future<void> checkIn(String day) => db.checkInsDao.checkIn(
    habitId: run,
    userId: 'u1',
    date: LocalDate.parse(day),
  );

  Future<void> open(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(tester, database: db);
    container.read(appRouterProvider).go('/profile');
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
  }

  testWidgets('before a profile syncs: the @username, an amber square', (
    tester,
  ) async {
    await open(tester);

    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('2026 · YOUR YEAR'), findsOneWidget);
    expect(find.text('sainty'), findsOneWidget);
    expect(find.text('@sainty'), findsOneWidget);
    expect(
      tester.widget<ProfileSquare>(find.byType(ProfileSquare)).light,
      SquareLight.amber,
    );
    expect(
      find.text('Your year starts with your first check-in.'),
      findsOneWidget,
    );
  });

  testWidgets('the display name, square light and streak', (tester) async {
    await db.profilesDao.applyRemote(
      userId: 'u1',
      displayName: 'Sainty',
      bio: null,
      squareLight: SquareLight.violet,
      updatedAt: DateTime.utc(2026),
    );
    for (final day in ['2026-12-04', '2026-12-05', '2026-12-06']) {
      await checkIn(day);
    }
    await open(tester);

    expect(find.text('Sainty'), findsOneWidget);
    expect(find.text('@sainty · 3-day streak'), findsOneWidget);
    expect(
      tester.widget<ProfileSquare>(find.byType(ProfileSquare)).light,
      SquareLight.violet,
    );
  });

  testWidgets('the year in sentences', (tester) async {
    for (final day in [
      '2026-10-01',
      '2026-10-02',
      '2026-10-03',
      '2026-11-20',
    ]) {
      await checkIn(day);
    }
    await open(tester);

    expect(
      find.text(
        'You showed up 4 days this year. Your longest run was 3 days, back '
        'in October.',
        findRichText: true,
      ),
      findsOneWidget,
    );
  });

  testWidgets('a run still going says so', (tester) async {
    for (final day in ['2026-12-05', '2026-12-06']) {
      await checkIn(day);
    }
    await open(tester);

    expect(
      find.text(
        'You showed up 2 days this year. Your longest run is 2 days, and '
        'it’s still going.',
        findRichText: true,
      ),
      findsOneWidget,
    );
  });

  testWidgets('Settings opens from the header', (tester) async {
    await open(tester);

    await tester.tap(find.bySemanticsLabel('Settings'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
  });
}
