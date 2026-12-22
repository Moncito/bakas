import 'dart:math';
import 'dart:ui' show Brightness, Color;

import 'package:bakas/core/place/weather.dart';
import 'package:bakas/core/theme/palette.dart';
import 'package:bakas/features/memories/domain/day_light.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  DateTime at(int hour, [int minute = 0]) =>
      DateTime(2026, 12, 5, hour, minute);

  test('the light follows the clock when the place is unknown', () {
    expect(SunLight.at(at(4, 59)), SunLight.night);
    expect(SunLight.at(at(7)), SunLight.morning);
    expect(SunLight.at(at(13)), SunLight.midday);
    expect(SunLight.at(at(17, 30)), SunLight.golden);
    expect(SunLight.at(at(19)), SunLight.night);
  });

  test('and the real sunset when it is known', () {
    // Manila in December against a long June evening further north.
    expect(
      SunLight.at(at(18, 25), sunset: at(17, 26)),
      SunLight.night,
    );
    expect(SunLight.at(at(18, 25), sunset: at(21)), SunLight.midday);
    expect(SunLight.at(at(21, 30), sunset: at(21)), SunLight.golden);
  });

  test('only wet weather rains', () {
    for (final sky in Sky.values) {
      expect(
        (sun: SunLight.night, sky: sky).rains,
        {Sky.drizzle, Sky.rain, Sky.storm}.contains(sky),
        reason: sky.name,
      );
    }
    expect((sun: SunLight.night, sky: null).rains, isFalse);
  });

  test('text stays readable in every light', () {
    double contrast(Color a, Color b) {
      final (x, y) = (a.computeLuminance(), b.computeLuminance());
      return (max(x, y) + 0.05) / (min(x, y) + 0.05);
    }

    for (final (brightness, palette) in [
      (Brightness.light, BakasPalette.day),
      (Brightness.dark, BakasPalette.night),
    ]) {
      for (final sun in SunLight.values) {
        for (final sky in [null, ...Sky.values]) {
          final top = (sun: sun, sky: sky).color(brightness);
          final reason = '${brightness.name} ${sun.name} ${sky?.name}';
          // The date and title sit at the top, on the strongest light.
          expect(
            contrast(palette.ink, top),
            greaterThanOrEqualTo(4.5),
            reason: reason,
          );
          // The weather credit can scroll up to the top bar at most, an
          // eighth of the way down, where a quarter of the light is gone.
          expect(
            contrast(
              palette.inkBody,
              Color.lerp(top, palette.memoryBackground, 0.26)!,
            ),
            greaterThanOrEqualTo(4.5),
            reason: '$reason, credit',
          );
        }
      }
    }
  });
}
