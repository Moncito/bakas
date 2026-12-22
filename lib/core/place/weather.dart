import 'dart:convert';
import 'dart:io';

import 'package:bakas/core/place/place.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the sky was doing, from a WMO weather code.
enum Sky {
  clear,
  partlyCloudy,
  cloudy,
  fog,
  drizzle,
  rain,
  snow,
  storm
  ;

  /// The sky for a WMO weather interpretation [code] (as Open-Meteo sends
  /// it), or null for one it doesn't use.
  static Sky? fromCode(int code) => switch (code) {
    0 || 1 => clear,
    2 => partlyCloudy,
    3 => cloudy,
    45 || 48 => fog,
    >= 51 && <= 57 => drizzle,
    >= 61 && <= 67 || >= 80 && <= 82 => rain,
    >= 71 && <= 77 || 85 || 86 => snow,
    >= 95 && <= 99 => storm,
    _ => null,
  };
}

/// The weather at a place and hour: its WMO code and °C.
typedef Weather = ({int code, double celsius});

/// Looks up the weather at a place around a time. Null when the service has
/// none for it; throws when it can't be reached.
typedef WeatherLookup =
    Future<Weather?> Function(CheckInPlace place, DateTime time);

/// [WeatherLookup] from Open-Meteo's free API: no account or key, but only
/// for non-commercial use (a paid plan is needed before Bakas charges) and
/// with a linked credit next to the weather. It gets the position rounded to
/// about 11 km and the hour, nothing about the user.
abstract final class OpenMeteo {
  static const Duration _timeout = Duration(seconds: 15);

  /// The request for [place] at the hour nearest [time].
  static Uri request(CheckInPlace place, DateTime time) {
    final utc = time.toUtc().add(const Duration(minutes: 30));
    final hour =
        '${utc.toIso8601String().substring(0, 'yyyy-MM-ddTHH'.length)}:00';
    final area = place.forWeather;
    return Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '${area.latitude}',
      'longitude': '${area.longitude}',
      'hourly': 'temperature_2m,weather_code',
      'timezone': 'GMT',
      'start_hour': hour,
      'end_hour': hour,
    });
  }

  /// Reads the service's answer; null when it has no weather for the hour.
  static Weather? parse(String body) {
    if (jsonDecode(body) case {
      'hourly': {
        'temperature_2m': [final num celsius, ...],
        'weather_code': [final num code, ...],
      },
    }) {
      return (code: code.toInt(), celsius: celsius.toDouble());
    }
    return null;
  }

  static Future<Weather?> lookUp(CheckInPlace place, DateTime time) async {
    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final request = await client.getUrl(OpenMeteo.request(place, time));
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('Weather: ${response.statusCode}');
      }
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(_timeout);
      return parse(body);
    } finally {
      client.close(force: true);
    }
  }
}

/// Overridden with a fake in tests.
final Provider<WeatherLookup> weatherLookupProvider = Provider<WeatherLookup>(
  (ref) => OpenMeteo.lookUp,
);
