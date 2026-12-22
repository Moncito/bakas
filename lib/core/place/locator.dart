import 'package:bakas/core/place/place.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

/// Location is off for Bakas, or for the whole phone; only Settings can turn
/// it back on.
class LocationOff implements Exception {
  const LocationOff();
}

/// Where the phone is, asked once per tap. Overridden with a fake in tests.
abstract interface class Locator {
  /// Shows the system's location prompt, if it was never answered.
  Future<void> askPermission();

  /// Where the phone is now. The place has no name when that can't be looked
  /// up (offline). Throws [LocationOff], or something else when the phone
  /// can't tell.
  Future<CheckInPlace> find();

  /// The name of [place] ("Sampaloc"), or null when it can't be looked up.
  Future<String?> nameOf(CheckInPlace place);
}

/// [Locator] with the phone's own location and place-name services.
class DeviceLocator implements Locator {
  const DeviceLocator();

  static const Duration _positionTimeout = Duration(seconds: 15);
  static const Duration _nameTimeout = Duration(seconds: 5);

  @override
  Future<void> askPermission() async {
    if (await Geolocator.checkPermission() == LocationPermission.denied) {
      await Geolocator.requestPermission();
    }
  }

  @override
  Future<CheckInPlace> find() async {
    // Android can ask again after a first "no".
    await askPermission();
    final permission = await Geolocator.checkPermission();
    if (permission != LocationPermission.whileInUse &&
            permission != LocationPermission.always ||
        !await Geolocator.isLocationServiceEnabled()) {
      throw const LocationOff();
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        // About 100 m: enough to name the neighborhood.
        accuracy: LocationAccuracy.medium,
        timeLimit: _positionTimeout,
      ),
    );
    return CheckInPlace(
      latitude: position.latitude,
      longitude: position.longitude,
      name: await _name(position.latitude, position.longitude),
    );
  }

  @override
  Future<String?> nameOf(CheckInPlace place) =>
      _name(place.latitude, place.longitude);

  Future<String?> _name(double latitude, double longitude) async {
    try {
      final found = await Geocoding()
          .placemarkFromCoordinates(latitude, longitude)
          .timeout(_nameTimeout);
      return found.isEmpty ? null : placeName(found.first);
    } on Object {
      return null;
    }
  }
}

/// The most local name people use for [placemark]: the district, else the
/// city, else the province.
String? placeName(Placemark placemark) => [
  placemark.subLocality,
  placemark.locality,
  placemark.subAdministrativeArea,
  placemark.administrativeArea,
].map((name) => name?.trim()).nonNulls.where((n) => n.isNotEmpty).firstOrNull;

final Provider<Locator> locatorProvider = Provider<Locator>(
  (ref) => const DeviceLocator(),
);
