import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/habits/presentation/check_in_done_screen.dart';
import 'package:bakas/features/habits/presentation/check_in_sheet.dart';
import 'package:bakas/features/habits/presentation/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/pump_app.dart';

final _today = LocalDate.parse('2026-12-06');

void main() {
  late AppDatabase db;
  late String run;

  setUp(() async {
    db = openTestDatabase();
    run = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Morning run',
      icon: 'x',
      color: '#E8472A',
      now: DateTime.utc(2026),
    );
  });

  Future<void> checkIn(int daysAgo) => db.checkInsDao.checkIn(
    habitId: run,
    userId: 'u1',
    date: _today.addDays(-daysAgo),
  );

  Future<GoRouter> open(WidgetTester tester, String location) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(tester, database: db);
    final router = container.read(appRouterProvider)..go(location);
    await tester.pumpAndSettle();
    return router;
  }

  /// Opens the check-in sheet for the run, adds [note] and [mood], saves.
  Future<void> saveFromSheet(
    WidgetTester tester, {
    String? note,
    String? mood,
  }) async {
    await open(tester, '/check-in?habit=$run');
    if (note != null) await tester.enterText(find.byType(TextField), note);
    if (mood != null) await tester.tap(find.text(mood));
    await tester.pump();
    await tester.ensureVisible(find.text('Light up today'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light up today'));
    await tester.pumpAndSettle();
  }

  testWidgets('saving from the sheet shows the streak kept, with chips', (
    tester,
  ) async {
    await checkIn(2);
    await checkIn(1);
    final semantics = tester.ensureSemantics();
    final haptics = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await saveFromSheet(tester, note: 'Ang ganda ng umaga.', mood: 'Good');

    expect(find.byType(CheckInSheet), findsNothing);
    expect(find.byType(CheckInDoneScreen), findsOneWidget);
    expect(find.text('DAY 3 · STREAK KEPT'), findsOneWidget);
    expect(find.text('Today is lit.', findRichText: true), findsOneWidget);
    expect(
      find.text('Future you will love stepping back into this one.'),
      findsOneWidget,
    );
    expect(find.text('+1 NOTE'), findsOneWidget);
    expect(find.text('MOOD · GOOD'), findsOneWidget);
    expect(find.text('+1 PHOTO'), findsNothing);
    expect(
      find.bySemanticsLabel(
        'This habit’s last four weeks. Today’s square is lit.',
      ),
      findsOneWidget,
    );
    expect(haptics, ['HapticFeedbackType.mediumImpact']);
    semantics.dispose();
  });

  testWidgets('a first check-in is a new start, without chips', (
    tester,
  ) async {
    await saveFromSheet(tester);

    expect(find.byType(CheckInDoneScreen), findsOneWidget);
    expect(find.text('DAY 1 · A NEW START'), findsOneWidget);
    expect(find.textContaining('+1'), findsNothing);
    expect(find.textContaining('MOOD'), findsNothing);
  });

  testWidgets('a photo shows its chip', (tester) async {
    await checkIn(0);
    await open(tester, '/check-in/done?habit=$run&photo=true&mood=great');

    expect(find.text('+1 PHOTO'), findsOneWidget);
    expect(find.text('+1 NOTE'), findsNothing);
    expect(find.text('MOOD · GREAT'), findsOneWidget);
  });

  testWidgets('Back to today returns Home', (tester) async {
    await saveFromSheet(tester);

    await tester.tap(find.text('Back to today'));
    await tester.pumpAndSettle();

    expect(find.byType(CheckInDoneScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('without a habit it goes Home', (tester) async {
    await open(tester, '/check-in/done');

    expect(find.byType(CheckInDoneScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('works in Filipino', (tester) async {
    await checkIn(1);
    await checkIn(0);
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      database: db,
      locale: const Locale('fil'),
    );
    container
        .read(appRouterProvider)
        .go('/check-in/done?habit=$run&note=true&mood=good');
    await tester.pumpAndSettle();

    expect(find.text('DAY 2 · TULOY ANG STREAK'), findsOneWidget);
    expect(find.text('Balik sa Ngayon'), findsOneWidget);
    expect(find.text('+1 NOTE'), findsOneWidget);
  });
}
