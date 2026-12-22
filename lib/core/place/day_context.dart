import 'dart:async';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/network/network_status.dart';
import 'package:bakas/core/place/locator.dart';
import 'package:bakas/core/place/place.dart';
import 'package:bakas/core/place/weather.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Looks up what a check-in's place is still missing — its weather, and its
/// name if the phone was offline — in the background, whenever there may be
/// a connection. Check-ins without a place are never looked at.
class DayContextFiller {
  DayContextFiller({
    required this.db,
    required this.userId,
    required this.weather,
    required this.locator,
    required this.clock,
  });

  /// How far back it still looks: Open-Meteo's forecast API, which covers
  /// the free and the cheapest paid plan, keeps about three months.
  static const Duration reach = Duration(days: 60);

  final AppDatabase db;
  final String userId;
  final WeatherLookup weather;
  final Locator locator;
  final DateTime Function() clock;

  Future<void>? _running;
  bool _again = false;
  bool _disposed = false;

  /// Fills in what it can; a call while one runs makes it go once more.
  Future<void> fill() {
    if (_running case final running?) {
      _again = true;
      return running;
    }
    return _running = _fill().whenComplete(() => _running = null);
  }

  Future<void> _fill() async {
    do {
      _again = false;
      if (_disposed) return;
      final waiting = await db.checkInsDao.missingContext(
        userId,
        since: clock().subtract(reach),
      );
      for (final checkIn in waiting) {
        if (_disposed) return;
        final place = CheckInPlace(
          latitude: checkIn.placeLat!,
          longitude: checkIn.placeLng!,
        );
        final at = checkIn.placeAt!;
        if (checkIn.placeName == null) {
          final name = await locator.nameOf(place);
          if (_disposed) return;
          if (name != null) {
            await db.checkInsDao.setPlaceName(checkIn.id, at: at, name: name);
          }
        }
        if (checkIn.weatherCode == null) {
          final Weather? found;
          try {
            found = await weather(place, at);
          } on Object {
            // Offline or the service is down: the next run tries again.
            return;
          }
          if (_disposed) return;
          if (found != null) {
            await db.checkInsDao.setWeather(checkIn.id, at: at, weather: found);
          }
        }
      }
    } while (_again);
  }

  void dispose() => _disposed = true;
}

/// [DayContextFiller] for the signed-in user. `BakasApp` watches it: it runs
/// when the app opens or comes back, and when a connection does.
final Provider<DayContextFiller?> dayContextProvider =
    Provider.autoDispose<DayContextFiller?>((ref) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return null;
      final filler = DayContextFiller(
        db: ref.watch(appDatabaseProvider),
        userId: user.userId,
        weather: ref.watch(weatherLookupProvider),
        locator: ref.watch(locatorProvider),
        clock: ref.watch(clockProvider),
      );
      final network = ref.watch(networkStatusProvider).changes.listen((kind) {
        if (kind != NetworkKind.none) unawaited(filler.fill());
      });
      final lifecycle = AppLifecycleListener(
        onResume: () => unawaited(filler.fill()),
      );
      ref
        ..onDispose(filler.dispose)
        ..onDispose(network.cancel)
        ..onDispose(lifecycle.dispose);
      unawaited(filler.fill());
      return filler;
    });
