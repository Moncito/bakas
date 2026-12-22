import 'dart:math';

import 'package:bakas/core/utils/local_date.dart';

/// Julian date of the Unix epoch, and of noon on 1 January 2000.
const double _unixEpoch = 2440587.5;
const double _j2000 = 2451545;

double _rad(double degrees) => degrees * pi / 180;

/// When the sun set on [date] at a position (UTC), worked out on the phone
/// with the sunrise equation (good to a minute or two). Null where it didn't
/// set that day, near the poles.
DateTime? sunsetOn(
  LocalDate date, {
  required double latitude,
  required double longitude,
}) {
  final noon = DateTime.utc(date.year, date.month, date.day, 12);
  final days =
      noon.millisecondsSinceEpoch / Duration.millisecondsPerDay +
      _unixEpoch -
      _j2000 +
      0.0008;
  final solarNoon = days - longitude / 360;
  final anomaly = _rad((357.5291 + 0.98560028 * solarNoon) % 360);
  final center =
      1.9148 * sin(anomaly) +
      0.02 * sin(2 * anomaly) +
      0.0003 * sin(3 * anomaly);
  final ecliptic = _rad(
    (anomaly * 180 / pi + center + 180 + 102.9372) % 360,
  );
  final transit =
      _j2000 + solarNoon + 0.0053 * sin(anomaly) - 0.0069 * sin(2 * ecliptic);
  final declination = asin(sin(ecliptic) * sin(_rad(23.4397)));
  // -0.833°: the sun's upper edge at the horizon, with refraction.
  final hourAngle =
      (sin(_rad(-0.833)) - sin(_rad(latitude)) * sin(declination)) /
      (cos(_rad(latitude)) * cos(declination));
  if (hourAngle.abs() > 1) return null;
  final sunset = transit + acos(hourAngle) / (2 * pi);
  return DateTime.fromMillisecondsSinceEpoch(
    ((sunset - _unixEpoch) * Duration.millisecondsPerDay).round(),
    isUtc: true,
  );
}
