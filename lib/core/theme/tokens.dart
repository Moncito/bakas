import 'package:flutter/painting.dart';

/// Raw design tokens (PROJECT_PLAN.md §3, ported from Groove `theme/tokens.ts`).
///
/// Widgets should not read these directly — use `context.palette`,
/// `Theme.of(context).textTheme` and `context.bakasText` so day/night and
/// text scaling apply. Spacing, radii and grid metrics are fine to use as-is.

/// Day palette (§3.1).
abstract final class DayColors {
  static const Color background = Color(0xFFF7F4EF);
  static const Color surface = Color(0xFFEEE9E1);
  static const Color surfaceRaised = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF111008);
  static const Color inkSecondary = Color(0xFF6B6558);
  static const Color inkTertiary = Color(0xFFA89F93);
  static const Color border = Color(0xFFE0D9CF);
  static const Color accent = Color(0xFFE8472A);
  static const Color accentSoft = Color(0xFFFDE8E4);

  /// Groove `shadow`: ink at 8 %.
  static const Color shadow = Color(0x14111008);
}

/// Night (ambient) palette (§3.3).
abstract final class NightColors {
  static const Color background = Color(0xFF12110D);
  static const Color surface = Color(0xFF1C1A15);
  static const Color surfaceRaised = Color(0xFF26231C);
  static const Color ink = Color(0xFFF7F4EF);
  static const Color inkSecondary = Color(0xFFA89F93);
  static const Color inkTertiary = Color(0xFF6B6558);
  static const Color border = Color(0xFF2E2A22);
  static const Color accent = Color(0xFFF0603F);

  /// Not in the plan: night accent at ~16 % over the night background.
  /// Placeholder until the Tokens board defines it.
  static const Color accentSoft = Color(0xFF3A1F17);

  /// Not in the plan: a deeper shadow for dark surfaces. Placeholder.
  static const Color shadow = Color(0x52000000);
}

/// Contribution grid "light" scale (§3.2) — squares glow like lit windows.
abstract final class GridColors {
  static const Color empty = Color(0xFFDDD8D0);
  static const Color glow1 = Color(0xFFF3DDB5);
  static const Color glow2 = Color(0xFFEDB868);
  static const Color glow3 = Color(0xFFE0892F);
  static const Color glow4 = Color(0xFFB4531B);

  /// Not in the plan: empty squares at night use the raised night surface so
  /// they don't glare. Placeholder until the Tokens board defines it.
  static const Color emptyNight = NightColors.surfaceRaised;
}

/// Font family names, as declared in `pubspec.yaml`.
abstract final class FontFamilies {
  /// UI and body text.
  static const String inter = 'Inter';

  /// Memory headings and day titles.
  static const String serif = 'InstrumentSerif';

  /// Dates, times and streak numbers.
  static const String mono = 'SpaceMono';
}

/// Spacing scale (Groove `spacing`).
abstract final class Spacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
  static const double xxxl = 64;
}

/// Corner radii (Groove `radius`).
abstract final class Radii {
  static const double sm = 4;
  static const double md = 8;
  static const double lg = 16;
  static const double xl = 24;
  static const double full = 9999;
}

/// Contribution grid geometry (Groove `grid`; 53 weeks per PROJECT_PLAN.md M2).
abstract final class GridMetrics {
  static const double cellSize = 10;
  static const double cellGap = 2;
  static const int weeks = 53;
  static const int daysPerWeek = 7;
}
