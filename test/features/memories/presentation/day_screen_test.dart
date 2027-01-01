import 'dart:io';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/links/links.dart';
import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/core/place/sun.dart';
import 'package:bakas/core/place/weather.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/memories/domain/day_light.dart';
import 'package:bakas/features/memories/presentation/day_light_background.dart';
import 'package:bakas/features/memories/presentation/day_screen.dart';
import 'package:bakas/features/memories/presentation/memories_screen.dart';
import 'package:bakas/features/memories/presentation/time_dial_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_place.dart';
import '../../../helpers/fake_voice.dart';
import '../../../helpers/pump_app.dart';

/// A Saturday; the test clock is Sunday 6 Dec 2026, noon (pump_app).
final _day = LocalDate.parse('2026-12-05');

void main() {
  late AppDatabase db;
  late String run;
  late String read;

  setUp(() async {
    db = openTestDatabase();
    run = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Morning run',
      icon: 'move',
      color: HabitColor.coral.hex,
      now: DateTime(2026),
    );
    read = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Read',
      icon: 'book',
      color: HabitColor.values[1].hex,
      now: DateTime(2026),
    );
  });

  Future<void> leaveDay() async {
    await db.checkInsDao.checkIn(
      habitId: run,
      userId: 'u1',
      date: _day,
      note: 'Ulan pero tuloy.',
      photoPath: 'photos/run.jpg',
      mood: Mood.good,
      now: DateTime(2026, 12, 5, 7),
    );
    await db.checkInsDao.checkIn(
      habitId: read,
      userId: 'u1',
      date: _day,
      photoPath: 'photos/book.jpg',
      mood: Mood.great,
      now: DateTime(2026, 12, 5, 19, 30),
    );
  }

  Future<GoRouter> open(
    WidgetTester tester,
    String location, {
    Locale? locale,
    FakeWeather? weather,
    List<Override> overrides = const [],
  }) async {
    tester.view
      ..physicalSize = const Size(1170, 2532)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final container = await pumpBakasApp(
      tester,
      database: db,
      locale: locale,
      weather: weather,
      overrides: [
        // Photo files are missing in tests: their placeholder shows.
        documentsDirectoryProvider.overrideWith(
          (ref) async => Directory.systemTemp,
        ),
        ...overrides,
      ],
    );
    final router = container.read(appRouterProvider)..go(location);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    return router;
  }

  String? openDate(GoRouter router) => router
      .routerDelegate
      .currentConfiguration
      .pathParameters[RouteParams.date];

  group('Day', () {
    testWidgets('shows everything left that day, merged', (tester) async {
      await leaveDay();
      await open(tester, '/memories/2026-12-05');

      expect(find.text('SAT · DEC 5 · 2026'), findsOneWidget);
      // Named after the last check-in (7:30 PM).
      expect(
        find.text('A Saturday evening', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('MOOD · GOOD'), findsOneWidget);
      expect(find.text('MOOD · GREAT'), findsOneWidget);
      expect(find.text('“Ulan pero tuloy.”'), findsOneWidget);
      expect(find.text('Note · Morning run'), findsOneWidget);
      expect(find.text('Morning run'), findsOneWidget);
      expect(find.text('Read'), findsOneWidget);
      expect(find.textContaining('1 OF 2'), findsOneWidget);
    });

    Future<void> shareRun() => db.sharedPhotosDao.share(
      userId: 'u1',
      habitId: run,
      date: _day,
      photoPath: 'photos/run.jpg',
      id: () => 's1',
    );

    testWidgets('a photo nobody else sees has no label', (tester) async {
      await leaveDay();
      await open(tester, '/memories/2026-12-05');

      expect(find.text('SHARED'), findsNothing);
      expect(
        find.bySemanticsLabel('Options for this shared photo'),
        findsNothing,
      );
    });

    testWidgets('a shared photo says so, only on that photo', (tester) async {
      await leaveDay();
      await shareRun();
      await db.sharedPhotosDao.markUploaded('s1', DateTime.utc(2026, 12, 5));
      await open(tester, '/memories/2026-12-05');

      expect(find.text('SHARED'), findsOneWidget);

      await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
      await tester.pumpAndSettle();
      expect(find.textContaining('2 OF 2'), findsOneWidget);
      expect(find.text('SHARED'), findsNothing);
    });

    testWidgets('one not uploaded yet waits', (tester) async {
      await leaveDay();
      await shareRun();
      await open(tester, '/memories/2026-12-05');

      expect(find.text('WAITING TO SHARE'), findsOneWidget);
    });

    testWidgets('⋯ › Stop sharing asks, then takes the photo back', (
      tester,
    ) async {
      await leaveDay();
      await shareRun();
      await open(tester, '/memories/2026-12-05');

      await tester.tap(find.bySemanticsLabel('Options for this shared photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stop sharing'));
      await tester.pumpAndSettle();
      expect(
        find.text('Stop sharing this photo?', findRichText: true),
        findsOneWidget,
      );
      await tester.tap(find.text('Stop sharing'));
      await tester.pumpAndSettle();

      expect(find.text('Photo no longer shared.'), findsOneWidget);
      expect(find.text('WAITING TO SHARE'), findsNothing);
      // The photo itself stays on the day.
      expect(find.textContaining('1 OF 2'), findsOneWidget);
      final removal = await tester.runAsync(
        () => db.sharedPhotosDao.removals('u1'),
      );
      expect(removal!.single.habitId, run);
    });

    // 5 Dec 2026 in Sampaloc: sunset is worked out on the phone.
    Future<void> leavePlace({
      required DateTime at,
      bool weather = true,
    }) async {
      final id = await db.checkInsDao.checkIn(
        habitId: run,
        userId: 'u1',
        date: _day,
        place: testPlace,
        now: at,
      );
      if (!weather) return;
      await db.checkInsDao.setWeather(
        id,
        at: at.toUtc(),
        weather: (code: 61, celsius: 24.4),
      );
    }

    testWidgets('says where it was, with weather and sunset', (tester) async {
      await leavePlace(at: DateTime(2026, 12, 5, 19));
      final opened = <Uri>[];
      await open(
        tester,
        '/memories/2026-12-05',
        overrides: [
          openLinkProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
      );
      expect(
        find.text('A rainy evening in Sampaloc', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('24° · RAIN'), findsOneWidget);
      final sunset = sunsetOn(
        _day,
        latitude: 14.61,
        longitude: 121,
      )!.toLocal();
      expect(
        find.text('SUNSET ${DateFormat.jm('en').format(sunset)}'),
        findsOneWidget,
      );
      await tester.tap(find.text('Weather data by Open-Meteo.com'));
      expect(opened, [Uri.parse('https://open-meteo.com/')]);
    });

    DayLight? light(WidgetTester tester) => tester
        .widget<DayLightBackground>(find.byType(DayLightBackground))
        .light;

    testWidgets('has the light and weather it had', (tester) async {
      await leavePlace(at: DateTime(2026, 12, 5, 19));
      await open(tester, '/memories/2026-12-05');
      expect(light(tester), (sun: SunLight.night, sky: Sky.rain));
    });

    testWidgets('without a place, the light follows the last check-in', (
      tester,
    ) async {
      await db.checkInsDao.checkIn(
        habitId: run,
        userId: 'u1',
        date: _day,
        now: DateTime(2026, 12, 5, 7),
      );
      await open(tester, '/memories/2026-12-05');
      expect(light(tester), (sun: SunLight.morning, sky: null));
    });

    testWidgets('names the place while the weather is unknown', (tester) async {
      await leavePlace(at: DateTime(2026, 12, 5, 19), weather: false);
      await open(
        tester,
        '/memories/2026-12-05',
        weather: FakeWeather()..offline = true,
      );
      expect(
        find.text('A Saturday evening in Sampaloc', findRichText: true),
        findsOneWidget,
      );
      expect(find.textContaining('SUNSET'), findsOneWidget);
      expect(find.textContaining('Open-Meteo'), findsNothing);
    });

    testWidgets("a morning's rain does not name the evening", (tester) async {
      await leavePlace(at: DateTime(2026, 12, 5, 7));
      await db.checkInsDao.checkIn(
        habitId: read,
        userId: 'u1',
        date: _day,
        now: DateTime(2026, 12, 5, 19),
      );
      await open(tester, '/memories/2026-12-05');
      expect(
        find.text('A Saturday evening in Sampaloc', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('24° · RAIN'), findsOneWidget);
    });

    testWidgets('reads in Filipino', (tester) async {
      await leavePlace(at: DateTime(2026, 12, 5, 19));
      await open(tester, '/memories/2026-12-05', locale: const Locale('fil'));
      expect(
        find.text('Isang maulang gabi sa Sampaloc', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('24° · ULAN'), findsOneWidget);
    });

    testWidgets('plays the voice notes left that day', (tester) async {
      await db.checkInsDao.checkIn(
        habitId: run,
        userId: 'u1',
        date: _day,
        voice: testVoiceNote('voice/run.m4a'),
        now: DateTime(2026, 12, 5, 7),
      );
      await open(tester, '/memories/2026-12-05');

      expect(find.text('0:12'), findsOneWidget);
      await tester.tap(
        find.bySemanticsLabel('Play voice note from Morning run'),
      );
      await tester.pump();
      expect(find.bySemanticsLabel('Pause voice note'), findsOneWidget);
    });

    testWidgets('swiping shows the next photo', (tester) async {
      await leaveDay();
      await open(tester, '/memories/2026-12-05');

      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pumpAndSettle();

      expect(find.textContaining('2 OF 2'), findsOneWidget);
    });

    testWidgets('photos imported from the gallery join the day', (
      tester,
    ) async {
      await db.importedPhotosDao.addAll(
        'u1',
        [
          (photoPath: 'photos/old-a.jpg', takenAt: DateTime(2026, 12, 4, 9)),
          (photoPath: 'photos/old-b.jpg', takenAt: DateTime(2026, 12, 4, 14)),
        ],
        newId: () => '${DateTime.now().microsecondsSinceEpoch}',
      );
      await open(tester, '/memories/2026-12-04');

      // Named after the last one taken (2 PM); no habit was checked in.
      expect(
        find.text('A Friday afternoon', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Nothing left here this day.'), findsNothing);
      expect(find.byType(PageView), findsOneWidget);
      expect(find.textContaining('1 OF 2'), findsOneWidget);
      expect(find.text('Morning run'), findsNothing);
    });

    testWidgets('a day with nothing left is quiet', (tester) async {
      await open(tester, '/memories/2026-12-04');

      expect(find.text('A quiet Friday', findRichText: true), findsOneWidget);
      expect(find.text('Nothing left here this day.'), findsOneWidget);
      expect(find.byType(PageView), findsNothing);
      expect(light(tester), isNull);
    });

    testWidgets('steps to the previous and next day', (tester) async {
      final router = await open(tester, '/memories/2026-12-05');

      await tester.tap(find.bySemanticsLabel('Previous day, DEC 4'));
      await tester.pumpAndSettle();
      expect(openDate(router), '2026-12-04');
      expect(find.text('FRI · DEC 4 · 2026'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Next day, DEC 5'));
      await tester.pumpAndSettle();
      expect(openDate(router), '2026-12-05');
    });

    testWidgets('there is no next day after today', (tester) async {
      await open(tester, '/memories/2026-12-06');

      expect(find.text('SUN · DEC 6 · 2026'), findsOneWidget);
      expect(find.bySemanticsLabel('Next day, DEC 7'), findsNothing);
      expect(find.bySemanticsLabel('Previous day, DEC 5'), findsOneWidget);
    });

    testWidgets('links to the time-dial', (tester) async {
      await open(tester, '/memories/2026-12-05');

      await tester.tap(find.text('Open time-dial'));
      await tester.pumpAndSettle();

      expect(find.byType(TimeDialScreen), findsOneWidget);
    });

    testWidgets('back returns to Memories', (tester) async {
      await open(tester, '/memories/2026-12-05');

      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();

      expect(find.byType(DayScreen), findsNothing);
      expect(find.byType(MemoriesScreen), findsOneWidget);
    });

    for (final location in ['/memories/2026-12-07', '/memories/2026-02-30']) {
      testWidgets('$location (future or not a day) opens Memories', (
        tester,
      ) async {
        await open(tester, location);

        expect(find.byType(DayScreen), findsNothing);
        expect(find.byType(MemoriesScreen), findsOneWidget);
      });
    }

    testWidgets('works in Filipino', (tester) async {
      await leaveDay();
      await open(tester, '/memories/2026-12-05', locale: const Locale('fil'));

      expect(
        find.text('Isang gabi ng Sabado', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Tala · Morning run'), findsOneWidget);
    });
  });
}
