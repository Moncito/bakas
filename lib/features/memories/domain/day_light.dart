import 'dart:ui' show Brightness, Color;

import 'package:bakas/core/place/weather.dart';
import 'package:bakas/core/theme/tokens.dart';

/// The sun at the time a day is remembered by.
enum SunLight {
  morning,
  midday,

  /// Around sunset.
  golden,

  /// After dark.
  night
  ;

  /// How long before and after sunset the light is golden.
  static const Duration _goldenHalf = Duration(minutes: 45);

  /// The light at a local [time]. [sunset] is that day's real one, when the
  /// place is known; otherwise the sun is taken to set at 6 PM.
  static SunLight at(DateTime time, {DateTime? sunset}) {
    if (time.hour < 5) return night;
    final set = sunset ?? DateTime(time.year, time.month, time.day, 18);
    if (time.isAfter(set.add(_goldenHalf))) return night;
    if (!time.isBefore(set.subtract(_goldenHalf))) return golden;
    return time.hour < 11 ? morning : midday;
  }
}

/// A past day's real light (decided Dec 2026): the sun when it was lived,
/// and its weather when that's known.
typedef DayLight = ({SunLight sun, Sky? sky});

/// How a [DayLight] looks.
extension DayLightLook on DayLight {
  /// Rain falls in it.
  bool get rains => switch (sky) {
    Sky.drizzle || Sky.rain || Sky.storm => true,
    _ => false,
  };

  /// The color at the top of the screen, for the light or dark theme.
  Color color(Brightness brightness) {
    final colors = DayLightColors.of(brightness);
    final clear = switch (sun) {
      SunLight.morning => colors.morning,
      SunLight.midday => colors.midday,
      SunLight.golden => colors.golden,
      SunLight.night => colors.night,
    };
    // Clouds take the sun's color away; some of it still shows through.
    final (cover, amount) = switch (sky) {
      null || Sky.clear => (clear, 0.0),
      Sky.partlyCloudy => (colors.cloudy, 0.35),
      Sky.cloudy || Sky.fog || Sky.snow => (colors.cloudy, 0.8),
      Sky.drizzle || Sky.rain || Sky.storm => (colors.wet, 0.85),
    };
    return Color.lerp(clear, cover, amount)!;
  }
}
