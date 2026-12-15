import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/sync/sync_controller.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:bakas/features/habits/presentation/home_skeleton.dart';
import 'package:bakas/features/habits/presentation/offline_banner.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = openTestDatabase();
    final habit = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Morning run',
      icon: 'move',
      color: HabitColor.coral.hex,
    );
    // Never synced, so both wait to go up.
    for (final day in ['2026-12-05', '2026-12-06']) {
      await db.checkInsDao.checkIn(
        habitId: habit,
        userId: 'u1',
        date: LocalDate.parse(day),
      );
    }
  });

  Future<void> openHome(WidgetTester tester, {required bool offline}) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpBakasApp(
      tester,
      database: db,
      overrides: [syncOfflineProvider.overrideWithValue(offline)],
    );
  }

  testWidgets('offline: says so, and how many wait to sync', (tester) async {
    await openHome(tester, offline: true);

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('You’re offline'), findsOneWidget);
    expect(
      find.text('Keep going. Your bakas are saved on this phone.'),
      findsOneWidget,
    );
    expect(
      find.text('2 bakas waiting to sync', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('online: no banner', (tester) async {
    await openHome(tester, offline: false);

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('You’re offline'), findsNothing);
    expect(find.byType(OfflineBanner), findsOneWidget);
  });

  testWidgets('the loading skeleton says what it is, and holds still', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.day,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(body: HomeSkeleton()),
        ),
      ),
    );
    // Reduce Motion: no endless shimmer to wait on.
    await tester.pumpAndSettle();

    expect(find.text('LOADING YOUR DAY…'), findsOneWidget);
    expect(find.bySemanticsLabel('Loading your day…'), findsOneWidget);
    semantics.dispose();
  });
}
