import 'dart:async';
import 'dart:ui' as ui;

import 'package:alchemist/alchemist.dart';
import 'package:bakas/core/place/weather.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/features/memories/domain/day_light.dart';
import 'package:bakas/features/memories/presentation/day_light_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/golden.dart';

Widget _app(DayLight? light, ui.FragmentProgram? program) => ProviderScope(
  overrides: [dayLightProgramProvider.overrideWith((ref) => program)],
  child: SizedBox(
    width: 160,
    height: 240,
    child: DayLightBackground(light: light),
  ),
);

const DayLight _rain = (sun: SunLight.night, sky: Sky.rain);

void main() {
  DayLightPainter? painter(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((p) => p.painter)
      .whereType<DayLightPainter>()
      .firstOrNull;

  Future<void> pump(
    WidgetTester tester,
    DayLight? light, [
    ui.FragmentProgram? program,
  ]) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.day, home: _app(light, program)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the shader compiles and is drawn as a picture', (tester) async {
    final program = await tester.runAsync(
      () => ui.FragmentProgram.fromAsset('shaders/day_light.frag'),
    );
    await pump(tester, _rain, program);
    expect(painter(tester)!.image, isNotNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('is drawn again when the theme changes', (tester) async {
    final program = await tester.runAsync(
      () => ui.FragmentProgram.fromAsset('shaders/day_light.frag'),
    );
    Future<Color> bottom() async {
      final image = painter(tester)!.image!;
      final bytes = (await tester.runAsync(image.toByteData))!;
      final at = (image.width * (image.height - 1)) * 4;
      return Color.fromARGB(
        255,
        bytes.getUint8(at),
        bytes.getUint8(at + 1),
        bytes.getUint8(at + 2),
      );
    }

    await pump(tester, _rain, program);
    final day = await bottom();
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.night, home: _app(_rain, program)),
    );
    await tester.pumpAndSettle();
    final night = await bottom();

    expect(day.computeLuminance(), greaterThan(0.7));
    expect(night.computeLuminance(), lessThan(0.02));
  });

  testWidgets('falls back to a gradient without the shader', (tester) async {
    await pump(tester, _rain);
    expect(painter(tester)!.image, isNull);
    expect(painter(tester)!.light, _rain.color(Brightness.light));
    expect(tester.takeException(), isNull);
  });

  testWidgets('an empty day has no light', (tester) async {
    await pump(tester, null);
    expect(painter(tester), isNull);
  });

  unawaited(
    goldenTest(
      'DayLightBackground without the shader',
      fileName: 'day_light_background',
      builder: () => GoldenTestGroup(
        columns: 3,
        children: themedScenarios([
          ('morning', _app((sun: SunLight.morning, sky: null), null)),
          ('sunset', _app((sun: SunLight.golden, sky: Sky.clear), null)),
          ('rain', _app(_rain, null)),
        ]),
      ),
    ),
  );
}
