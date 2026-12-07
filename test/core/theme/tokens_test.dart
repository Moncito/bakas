import 'package:bakas/core/theme/palette.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Hex values copied from PROJECT_PLAN.md §3.1–§3.3.
  test('day palette matches the plan', () {
    expect(DayColors.background, const Color(0xFFF7F4EF));
    expect(DayColors.surface, const Color(0xFFEEE9E1));
    expect(DayColors.surfaceRaised, const Color(0xFFFFFFFF));
    expect(DayColors.ink, const Color(0xFF111008));
    expect(DayColors.inkSecondary, const Color(0xFF6B6558));
    expect(DayColors.inkTertiary, const Color(0xFFA89F93));
    expect(DayColors.border, const Color(0xFFE0D9CF));
    expect(DayColors.accent, const Color(0xFFE8472A));
    expect(DayColors.accentSoft, const Color(0xFFFDE8E4));
  });

  test('night palette matches the plan', () {
    expect(NightColors.background, const Color(0xFF12110D));
    expect(NightColors.surface, const Color(0xFF1C1A15));
    expect(NightColors.surfaceRaised, const Color(0xFF26231C));
    expect(NightColors.ink, const Color(0xFFF7F4EF));
    expect(NightColors.inkSecondary, const Color(0xFFA89F93));
    expect(NightColors.inkTertiary, const Color(0xFF6B6558));
    expect(NightColors.border, const Color(0xFF2E2A22));
    expect(NightColors.accent, const Color(0xFFF0603F));
  });

  test('grid uses the amber light scale', () {
    expect(GridColors.empty, const Color(0xFFDDD8D0));
    expect(GridColors.glow1, const Color(0xFFF3DDB5));
    expect(GridColors.glow2, const Color(0xFFEDB868));
    expect(GridColors.glow3, const Color(0xFFE0892F));
    expect(GridColors.glow4, const Color(0xFFB4531B));
  });

  group('BakasPalette.gridLevel', () {
    test('maps 0–4 to empty and glow1–glow4', () {
      const p = BakasPalette.day;
      expect(
        [for (var i = 0; i <= 4; i++) p.gridLevel(i)],
        [p.gridEmpty, p.glow1, p.glow2, p.glow3, p.glow4],
      );
    });

    test('clamps out-of-range levels', () {
      const p = BakasPalette.day;
      expect(p.gridLevel(-1), p.gridEmpty);
      expect(p.gridLevel(9), p.glow4);
    });

    test('night keeps the glow; empty squares stay visible on cards', () {
      expect(BakasPalette.night.glow3, BakasPalette.day.glow3);
      expect(BakasPalette.night.gridEmpty, GridColors.emptyNight);
      expect(GridColors.emptyNight, isNot(NightColors.surfaceRaised));
      expect(GridColors.emptyNight, isNot(NightColors.surface));
    });
  });

  test('lerp blends between day and night', () {
    final halfway = BakasPalette.day.lerp(BakasPalette.night, 0.5);
    expect(
      halfway.background,
      Color.lerp(DayColors.background, NightColors.background, 0.5),
    );
    expect(BakasPalette.day.lerp(BakasPalette.night, 1).ink, NightColors.ink);
  });
}
