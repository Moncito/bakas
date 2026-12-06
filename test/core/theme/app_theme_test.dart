import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/palette.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppTheme', () {
    test('day and night use their palettes', () {
      expect(AppTheme.day.brightness, Brightness.light);
      expect(AppTheme.day.scaffoldBackgroundColor, DayColors.background);
      expect(AppTheme.day.extension<BakasPalette>(), BakasPalette.day);
      expect(AppTheme.day.colorScheme.primary, DayColors.accent);

      expect(AppTheme.night.brightness, Brightness.dark);
      expect(AppTheme.night.scaffoldBackgroundColor, NightColors.background);
      expect(AppTheme.night.extension<BakasPalette>(), BakasPalette.night);
      expect(AppTheme.night.colorScheme.primary, NightColors.accent);
    });

    test('text is ink-colored Inter in both themes', () {
      final day = AppTheme.day.textTheme.bodyMedium!;
      expect(day.fontFamily, FontFamilies.inter);
      expect(day.color, DayColors.ink);
      expect(AppTheme.night.textTheme.bodyMedium!.color, NightColors.ink);
    });

    test('type scale matches the plan (size, line height, spacing)', () {
      final t = AppTheme.day.textTheme;
      void check(TextStyle? s, double size, double line, double spacing) {
        expect(s!.fontSize, size);
        expect(s.height! * size, closeTo(line, 0.001));
        expect(s.letterSpacing, spacing);
      }

      check(t.displayLarge, 72, 76, -1.5);
      check(t.displayMedium, 48, 52, -1.5);
      check(t.headlineLarge, 48, 52, -1);
      check(t.headlineMedium, 36, 40, -1);
      check(t.headlineSmall, 28, 32, -0.5);
      check(t.titleLarge, 24, 28, -0.5);
      check(t.bodyLarge, 16, 24, 0);
      check(t.bodyMedium, 15, 22, 0);
      check(t.labelLarge, 13, 18, 0.5);
      check(t.labelMedium, 12, 16, 0.5);
      check(t.labelSmall, 11, 15, 0.2);
    });

    test('Inter weights are applied to the variable font axis', () {
      final h1 = AppTheme.day.textTheme.headlineLarge!;
      expect(h1.fontWeight, FontWeight.w700);
      expect(h1.fontVariations, [const FontVariation.weight(700)]);
    });

    test('serif and mono keep the size but switch font', () {
      final h1 = AppTheme.day.textTheme.headlineLarge!;
      expect(h1.serif.fontFamily, FontFamilies.serif);
      expect(h1.serif.fontSize, 48);
      expect(h1.serif.fontVariations, isEmpty);
      expect(h1.mono.fontFamily, FontFamilies.mono);
      expect(h1.mono.color, DayColors.ink);
    });

    test('wordmark is black-weight Inter', () {
      final wordmark = AppTheme.day.extension<BakasTextStyles>()!.wordmark;
      expect(wordmark.fontWeight, FontWeight.w900);
      expect(wordmark.fontSize, 28);
      expect(wordmark.color, DayColors.ink);
    });
  });
}
