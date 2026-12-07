import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/habits/presentation/habit_form_screen.dart';
import 'package:bakas/features/onboarding/presentation/first_square_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = openTestDatabase());

  Future<void> open(WidgetTester tester, {Locale? locale}) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      database: db,
      locale: locale,
    );
    container.read(appRouterProvider).go('/onboarding/first-habit');
    await tester.pumpAndSettle();
  }

  Future<List<HabitRow>> habits(WidgetTester tester) async =>
      (await tester.runAsync(() => db.habitsDao.watchHabits('u1').first))!;

  Future<void> tapMakeOwn(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Make my own'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make my own'));
    await tester.pumpAndSettle();
  }

  bool continueEnabled(WidgetTester tester) =>
      tester.widget<InkWell>(find.widgetWithText(InkWell, 'Continue')).onTap !=
      null;

  testWidgets('shows step 2 and the eight starter habits', (tester) async {
    await open(tester);

    expect(find.text('2 OF 3'), findsOneWidget);
    for (final name in [
      'Move',
      'Read',
      'Journal',
      'Drink water',
      'Study',
      'Save money',
      'Pray / reflect',
      'Sleep early',
    ]) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
    expect(find.text('Ipon kahit ₱20'), findsOneWidget);
    expect(find.text('0 OF 3 PICKED'), findsOneWidget);
    expect(continueEnabled(tester), isFalse);
  });

  testWidgets('picks up to three, and a second tap unpicks', (tester) async {
    await open(tester);

    for (final name in ['Move', 'Read', 'Journal', 'Study']) {
      await tester.tap(find.text(name));
      await tester.pump();
    }
    // The fourth pick is ignored.
    expect(find.text('3 OF 3 PICKED'), findsOneWidget);

    await tester.tap(find.text('Read'));
    await tester.pump();
    expect(find.text('2 OF 3 PICKED'), findsOneWidget);
    expect(continueEnabled(tester), isTrue);
  });

  testWidgets('Continue saves the picks as habits and shows FirstSquare', (
    tester,
  ) async {
    await open(tester);

    await tester.tap(find.text('Move'));
    await tester.tap(find.text('Save money'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    final created = await habits(tester);
    expect(created.map((h) => h.name), ['Move', 'Save money']);
    expect(created.map((h) => h.color), [
      HabitColor.coral.hex,
      HabitColor.green.hex,
    ]);
    expect(created.map((h) => h.icon), ['move', 'save']);
    expect(find.byType(FirstSquareScreen), findsOneWidget);
  });

  testWidgets('habits are named in the app language', (tester) async {
    await open(tester, locale: const Locale('fil'));

    await tester.tap(find.text('Uminom ng tubig'));
    await tester.pump();
    await tester.tap(find.text('Tuloy'));
    await tester.pumpAndSettle();

    expect((await habits(tester)).single.name, 'Uminom ng tubig');
  });

  testWidgets('Make my own opens New habit, then continues', (tester) async {
    await open(tester);

    await tester.tap(find.text('Read'));
    await tapMakeOwn(tester);
    expect(find.byType(HabitFormScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Practice guitar');
    await tester.tap(find.text('Create habit'));
    await tester.pumpAndSettle();

    final names = (await habits(tester)).map((h) => h.name);
    expect(names, containsAll(['Practice guitar', 'Read']));
    expect(find.byType(FirstSquareScreen), findsOneWidget);
  });

  testWidgets('cancelling Make my own stays on FirstHabit', (tester) async {
    await open(tester);

    await tapMakeOwn(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('2 OF 3'), findsOneWidget);
    expect(await habits(tester), isEmpty);
  });
}
