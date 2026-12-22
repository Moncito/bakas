import 'dart:async';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/place/locator.dart';
import 'package:bakas/core/place/place.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/features/habits/presentation/check_in_done_screen.dart';
import 'package:bakas/features/habits/presentation/check_in_sheet.dart';
import 'package:bakas/features/habits/presentation/place_intro_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_place.dart';
import '../../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;
  late FakeLocator locator;
  late FakeWeather weather;

  setUp(() async {
    db = openTestDatabase();
    locator = FakeLocator();
    weather = FakeWeather();
    await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Read',
      icon: 'book',
      color: '#2AA8E8',
      now: DateTime.utc(2026),
    );
  });

  Future<void> open(WidgetTester tester, {bool explained = true}) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    if (explained) {
      await db.settingsDao.setValue(SettingsKeys.placeExplained, 'true');
    }
    final container = await pumpBakasApp(
      tester,
      database: db,
      locator: locator,
      weather: weather,
    );
    container.read(appRouterProvider).go('/check-in');
    await tester.pumpAndSettle();
  }

  Future<CheckInRow> saved(WidgetTester tester) async =>
      (await tester.runAsync(() => db.select(db.checkIns).getSingle()))!;

  testWidgets('explains the location once, before the prompt', (tester) async {
    await open(tester, explained: false);
    expect(locator.calls, isEmpty);

    await tester.tap(find.text('Place'));
    await tester.pumpAndSettle();
    expect(find.byType(PlaceIntroScreen), findsOneWidget);
    expect(find.text('Only when you tap Place'), findsOneWidget);
    expect(locator.calls, isEmpty);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.byType(PlaceIntroScreen), findsNothing);
    expect(locator.calls, ['ask', 'find']);
    expect(find.text('Sampaloc'), findsOneWidget);

    // Not explained again.
    await tester.tap(find.bySemanticsLabel('Remove place, Sampaloc'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Place'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckInSheet), findsOneWidget);
    expect(find.text('Sampaloc'), findsOneWidget);
  });

  testWidgets('saves the place, then its weather', (tester) async {
    await open(tester);
    await tester.tap(find.text('Place'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light up today'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckInDoneScreen), findsOneWidget);

    final row = await saved(tester);
    expect(row.placeName, 'Sampaloc');
    expect((row.placeLat, row.placeLng), (14.61, 121.0));
    expect(row.weatherCode, 61);
  });

  testWidgets('a removed place is not saved', (tester) async {
    await open(tester);
    await tester.tap(find.text('Place'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Remove place, Sampaloc'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light up today'));
    await tester.pumpAndSettle();
    expect((await saved(tester)).placeLat, isNull);
    expect(weather.calls, isEmpty);
  });

  testWidgets('lighting up does not wait for a slow place', (tester) async {
    locator.wait = Completer<void>();
    await open(tester);
    await tester.tap(find.text('Place'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Finding…'), findsOneWidget);

    await tester.tap(find.text('Light up today'));
    await tester.pumpAndSettle();
    expect(find.byType(CheckInDoneScreen), findsOneWidget);
    expect((await saved(tester)).placeLat, isNull);

    // Found afterwards: added to the check-in just made.
    locator.wait!.complete();
    await tester.pumpAndSettle();
    expect((await saved(tester)).placeName, 'Sampaloc');
  });

  testWidgets('offline, the place is added without a name', (tester) async {
    locator.place = CheckInPlace(latitude: 14.61, longitude: 121);
    await open(tester);
    await tester.tap(find.text('Place'));
    await tester.pumpAndSettle();
    expect(find.text('Place added'), findsOneWidget);
  });

  testWidgets('says how to turn location on when it is off', (tester) async {
    locator.error = const LocationOff();
    await open(tester);
    await tester.tap(find.text('Place'));
    await tester.pumpAndSettle();
    expect(find.text('Location is off for Bakas'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('Place'), findsOneWidget);
  });

  testWidgets('says so when the phone cannot tell', (tester) async {
    locator.error = TimeoutException('no fix');
    await open(tester);
    await tester.tap(find.text('Place'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Couldn’t find where you are'), findsOneWidget);
    expect(find.text('Place'), findsOneWidget);
  });
}
