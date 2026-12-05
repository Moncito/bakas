import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'ambient_mode.g.dart';

/// Night (ambient) hours: 22:00 up to 05:00 (PROJECT_PLAN.md §3.3).
const int nightStartHour = 22;
const int nightEndHour = 5;

/// Whether [time] falls in the night hours.
bool isNightHour(DateTime time) =>
    time.hour >= nightStartHour || time.hour < nightEndHour;

/// The next moment the ambient mode flips (22:00 or 05:00) after [time].
DateTime nextAmbientChange(DateTime time) {
  final todayStart = DateTime(time.year, time.month, time.day, nightEndHour);
  final todayNight = DateTime(time.year, time.month, time.day, nightStartHour);
  if (time.isBefore(todayStart)) return todayStart;
  if (time.isBefore(todayNight)) return todayNight;
  return DateTime(time.year, time.month, time.day + 1, nightEndHour);
}

/// The current time. Overridden in tests.
@Riverpod(keepAlive: true)
DateTime Function() clock(Ref ref) => DateTime.now;

/// True during night hours. Re-checks at the next 22:00 / 05:00 and when the
/// app comes back to the foreground (timers don't run while suspended).
@Riverpod(keepAlive: true)
class AmbientNight extends _$AmbientNight {
  @override
  bool build() {
    final now = ref.watch(clockProvider)();
    final timer = Timer(
      nextAmbientChange(now).difference(now),
      ref.invalidateSelf,
    );
    final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
    ref.onDispose(() {
      timer.cancel();
      lifecycle.dispose();
    });
    return isNightHour(now);
  }
}
