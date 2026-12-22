import 'package:bakas/core/place/locator.dart';
import 'package:bakas/core/place/place.dart';
import 'package:bakas/core/place/sun.dart';
import 'package:bakas/core/place/weather.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';

void main() {
  test('a place keeps about 1 km, and gives the weather about 11 km', () {
    final place = CheckInPlace(latitude: 14.61187, longitude: 120.99614);
    expect((place.latitude, place.longitude), (14.61, 121));
    expect(place.forWeather, (latitude: 14.6, longitude: 121));
  });

  group('sunset', () {
    // Expected times from Open-Meteo (Manila) and published almanacs.
    void expectSunset(
      String day,
      double latitude,
      double longitude,
      DateTime expected,
    ) {
      final sunset = sunsetOn(
        LocalDate.parse(day),
        latitude: latitude,
        longitude: longitude,
      )!;
      expect(
        sunset.difference(expected).inSeconds.abs(),
        lessThanOrEqualTo(180),
        reason: '$sunset, expected about $expected',
      );
    }

    test('matches in Manila, in winter and in summer', () {
      expectSunset('2026-12-21', 14.6, 121, DateTime.utc(2026, 12, 21, 9, 31));
      expectSunset('2026-06-21', 14.6, 121, DateTime.utc(2026, 6, 21, 10, 28));
    });

    test('matches west and south of Greenwich', () {
      // New York 4:32 PM EST; Sydney 8:05 PM AEDT.
      expectSunset(
        '2026-12-21',
        40.71,
        -74.01,
        DateTime.utc(2026, 12, 21, 21, 32),
      );
      expectSunset(
        '2026-12-21',
        -33.87,
        151.21,
        DateTime.utc(2026, 12, 21, 9, 5),
      );
    });

    test('is null where the sun never sets or never rises', () {
      for (final day in ['2026-06-21', '2026-12-21']) {
        expect(
          sunsetOn(LocalDate.parse(day), latitude: 78.2, longitude: 15.6),
          isNull,
        );
      }
    });
  });

  group('Open-Meteo', () {
    test('gets only the rough area and the nearest hour', () {
      final uri = OpenMeteo.request(
        CheckInPlace(latitude: 14.61187, longitude: 120.99614, name: 'Home'),
        DateTime.utc(2026, 12, 21, 23, 40),
      );
      expect(uri.host, 'api.open-meteo.com');
      expect(uri.queryParameters, {
        'latitude': '14.6',
        'longitude': '121.0',
        'hourly': 'temperature_2m,weather_code',
        'timezone': 'GMT',
        'start_hour': '2026-12-22T00:00',
        'end_hour': '2026-12-22T00:00',
      });
    });

    test('reads the answer, and an hour it has nothing for', () {
      expect(
        OpenMeteo.parse(
          '{"hourly":{"time":["2026-12-21T09:00"],'
          '"temperature_2m":[26.7],"weather_code":[53]}}',
        ),
        (code: 53, celsius: 26.7),
      );
      expect(
        OpenMeteo.parse(
          '{"hourly":{"time":["2026-12-21T09:00"],'
          '"temperature_2m":[null],"weather_code":[null]}}',
        ),
        isNull,
      );
    });

    test('codes map to a sky', () {
      expect(
        [0, 2, 3, 45, 53, 61, 81, 75, 96, 42].map(Sky.fromCode),
        [
          Sky.clear,
          Sky.partlyCloudy,
          Sky.cloudy,
          Sky.fog,
          Sky.drizzle,
          Sky.rain,
          Sky.rain,
          Sky.snow,
          Sky.storm,
          null,
        ],
      );
    });
  });

  test('a place is named after its district, else its city', () {
    expect(
      placeName(const Placemark(subLocality: 'Sampaloc', locality: 'Manila')),
      'Sampaloc',
    );
    expect(
      placeName(const Placemark(subLocality: ' ', locality: 'Manila')),
      'Manila',
    );
    expect(placeName(const Placemark()), isNull);
  });
}
