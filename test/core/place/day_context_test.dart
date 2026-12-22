import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/place/day_context.dart';
import 'package:bakas/core/place/place.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_place.dart';
import '../db/test_database.dart';

void main() {
  late AppDatabase db;
  late FakeLocator locator;
  late FakeWeather weather;
  late DayContextFiller filler;
  late String habit;
  final now = DateTime.utc(2026, 12, 6, 4);

  setUp(() async {
    db = openTestDatabase();
    locator = FakeLocator();
    weather = FakeWeather();
    filler = DayContextFiller(
      db: db,
      userId: 'u1',
      weather: weather.lookUp,
      locator: locator,
      clock: () => now,
    );
    habit = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Read',
      icon: 'book',
      color: '#2AA8E8',
    );
  });

  Future<void> checkIn({CheckInPlace? place, DateTime? at}) =>
      db.checkInsDao.checkIn(
        habitId: habit,
        userId: 'u1',
        date: LocalDate.parse('2026-12-06'),
        place: place,
        now: at ?? now,
      );
  Future<CheckInRow> saved() => db.select(db.checkIns).getSingle();

  test('adds the weather, without making the check-in sync again', () async {
    await checkIn(place: testPlace);
    final before = await saved();
    await filler.fill();

    final after = await saved();
    expect(after.placeName, 'Sampaloc');
    expect((after.weatherCode, after.weatherTemp), (61, 24.4));
    expect(after.updatedAt, before.updatedAt);
    expect(weather.calls.single.$2.isAtSameMomentAs(now), isTrue);
    expect(locator.calls, isEmpty);

    // Nothing is left to look up.
    await filler.fill();
    expect(weather.calls, hasLength(1));
  });

  test('never looks at a check-in without a place', () async {
    await checkIn();
    await filler.fill();
    expect(weather.calls, isEmpty);
    expect(locator.calls, isEmpty);
  });

  test('offline: fills in the name and the weather later', () async {
    weather.offline = true;
    locator.name = null;
    await checkIn(place: CheckInPlace(latitude: 14.61, longitude: 121));
    await filler.fill();
    expect((await saved()).weatherCode, isNull);
    expect((await saved()).placeName, isNull);

    weather.offline = false;
    locator.name = 'Sampaloc';
    await filler.fill();
    expect((await saved()).weatherCode, 61);
    expect((await saved()).placeName, 'Sampaloc');
  });

  test('gives up on a place older than the service covers', () async {
    await checkIn(
      place: testPlace,
      at: now.subtract(DayContextFiller.reach + const Duration(days: 1)),
    );
    await filler.fill();
    expect(weather.calls, isEmpty);
  });

  test('a new place replaces the old one and its weather', () async {
    await checkIn(place: testPlace);
    await filler.fill();
    await checkIn(
      place: CheckInPlace(latitude: 16.41, longitude: 120.6, name: 'Baguio'),
      at: now.add(const Duration(hours: 1)),
    );
    expect((await saved()).placeName, 'Baguio');
    expect((await saved()).weatherCode, isNull);

    // Weather found for the old place doesn't land on the new one.
    await db.checkInsDao.setWeather(
      (await saved()).id,
      at: now,
      weather: (code: 0, celsius: 30),
    );
    expect((await saved()).weatherCode, isNull);
  });

  test('checking in again without a place keeps it', () async {
    await checkIn(place: testPlace);
    await checkIn(at: now.add(const Duration(hours: 1)));
    expect((await saved()).placeName, 'Sampaloc');
  });
}
