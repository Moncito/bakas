import 'dart:async';

import 'package:bakas/core/place/locator.dart';
import 'package:bakas/core/place/place.dart';
import 'package:bakas/core/place/weather.dart';

/// Sampaloc, Manila.
final CheckInPlace testPlace = CheckInPlace(
  latitude: 14.6119,
  longitude: 120.9961,
  name: 'Sampaloc',
);

/// The phone's location and place names in tests.
class FakeLocator implements Locator {
  /// What [find] returns.
  CheckInPlace place = testPlace;

  /// Thrown by [find] instead, if set.
  Exception? error;

  /// While set, [find] waits for it.
  Completer<void>? wait;

  /// What [nameOf] returns.
  String? name = 'Sampaloc';

  /// What happened, in order: `ask`, `find`, `name`.
  final List<String> calls = [];

  @override
  Future<void> askPermission() async => calls.add('ask');

  @override
  Future<CheckInPlace> find() async {
    calls.add('find');
    await wait?.future;
    if (error case final error?) throw error;
    return place;
  }

  @override
  Future<String?> nameOf(CheckInPlace place) async {
    calls.add('name');
    return name;
  }
}

/// The weather service in tests.
class FakeWeather {
  /// Rain, 24.4°.
  Weather? answer = (code: 61, celsius: 24.4);

  bool offline = false;

  /// What was asked, in order.
  final List<(CheckInPlace, DateTime)> calls = [];

  Future<Weather?> lookUp(CheckInPlace place, DateTime time) async {
    calls.add((place, time));
    if (offline) throw Exception('offline');
    return answer;
  }
}
