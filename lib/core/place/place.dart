import 'package:flutter/foundation.dart';

/// Where a check-in was made: an area about 1 km wide, never the exact spot
/// (decided Dec 2026, PROJECT_PLAN.md §5.1). Private, never synced.
@immutable
class CheckInPlace {
  /// Rounds the position to two decimals (about 1 km).
  CheckInPlace({
    required double latitude,
    required double longitude,
    this.name,
  }) : latitude = _round(latitude, 100),
       longitude = _round(longitude, 100);

  final double latitude;
  final double longitude;

  /// "Sampaloc", or null until the phone can look it up (offline).
  final String? name;

  /// The position for the weather service: one decimal, about 11 km.
  ({double latitude, double longitude}) get forWeather =>
      (latitude: _round(latitude, 10), longitude: _round(longitude, 10));

  static double _round(double value, int steps) =>
      (value * steps).roundToDouble() / steps;

  @override
  bool operator ==(Object other) =>
      other is CheckInPlace &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.name == name;

  @override
  int get hashCode => Object.hash(latitude, longitude, name);
}
