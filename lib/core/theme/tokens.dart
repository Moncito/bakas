import 'dart:ui' show Brightness;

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

  // From the v1 prototype screens (design canvas), beyond the Tokens board.

  /// Body copy under headings (EmptyMemories, ErrorState, EmailEntry).
  static const Color inkBody = Color(0xFF4F4A40);

  /// Coral for text and destructive actions ("Save", "Delete account").
  static const Color accentInk = Color(0xFFB9321A);

  /// Text on a filled [accentInk] button (DeleteAccount "Delete forever").
  static const Color onAccentInk = Color(0xFFFFFFFF);

  /// Switch knob (prototype Settings toggles).
  static const Color switchThumb = Color(0xFFFFFFFF);

  /// Text on coral buttons ("Leave today's bakas").
  static const Color onAccent = ink;

  /// Bottom-sheet drag handle.
  static const Color handle = Color(0xFFD3CCC1);

  /// Backdrop behind sheets: ink at 75 % (renders as #4A4740 over cream).
  static const Color scrim = Color(0xBF111008);

  /// Positive status ("Available" check on Username).
  static const Color success = Color(0xFF1E8A3E);

  /// Positive status text, darker for contrast on [background].
  static const Color successInk = Color(0xFF1E6E33);

  /// Behind a remembered day (prototype Day: warm stone, a step darker
  /// than [surface]).
  static const Color memoryBackground = Color(0xFFE9E4DC);

  /// Chips on [memoryBackground] (prototype Day: "MOOD · GOOD").
  static const Color memoryChip = Color(0xFFD9D3C9);

  /// The dark "On this day" card (prototype Memories).
  static const Color memoryCard = Color(0xFF3B3A33);

  /// Text on [memoryCard].
  static const Color onMemoryCard = background;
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

  // Night versions of the prototype-only roles: placeholders, the prototype
  // has no night screens for them yet.

  /// Placeholder: lighter than inkSecondary, as day inkBody is darker.
  static const Color inkBody = Color(0xFFC9C1B5);

  /// Placeholder: the night accent already reads well on dark surfaces.
  static const Color accentInk = accent;

  /// Dark text on the bright night coral, for contrast. Not in the
  /// prototype (no night DeleteAccount); placeholder like the other night
  /// values.
  static const Color onAccentInk = background;

  /// Switch knob: light on the dark night track. Placeholder (no night
  /// Settings in the prototype).
  static const Color switchThumb = ink;

  /// Placeholder: dark text on the coral button, like day.
  static const Color onAccent = background;

  /// Placeholder.
  static const Color handle = inkTertiary;

  /// Placeholder: black at 60 %.
  static const Color scrim = Color(0x99000000);

  /// Placeholder until the night design covers onboarding.
  static const Color success = Color(0xFF3CCF6E);
  static const Color successInk = success;

  /// Placeholder: the prototype has no night Day screen yet.
  static const Color memoryBackground = surface;

  /// Placeholder, a step lighter than [memoryBackground] like day.
  static const Color memoryChip = surfaceRaised;

  /// Placeholder: the prototype has no night Memories screen yet.
  static const Color memoryCard = surfaceRaised;

  /// Placeholder.
  static const Color onMemoryCard = ink;
}

/// The light a past day had, at the top of the Day screen (decided Dec 2026,
/// no artboard). Every one, mixed in any way, keeps the theme's ink readable.
enum DayLightColors {
  day(
    morning: Color(0xFFFBDFAE),
    midday: Color(0xFFF7EBCB),
    golden: Color(0xFFEFA574),
    night: Color(0xFFA9AFCB),
    cloudy: Color(0xFFCBCFCF),
    wet: Color(0xFF9FB0B9),
  ),

  dark(
    morning: Color(0xFF4A3A20),
    midday: Color(0xFF3D3726),
    golden: Color(0xFF5A3420),
    night: Color(0xFF2A2F49),
    cloudy: Color(0xFF34393B),
    wet: Color(0xFF2F3E47),
  )
  ;

  const DayLightColors({
    required this.morning,
    required this.midday,
    required this.golden,
    required this.night,
    required this.cloudy,
    required this.wet,
  });

  static DayLightColors of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : day;

  final Color morning;
  final Color midday;
  final Color golden;
  final Color night;
  final Color cloudy;
  final Color wet;
}

/// How long a day's light takes to fade in.
const Duration dayLightFade = Duration(milliseconds: 600);

/// Contribution grid "light" scale (§3.2) — squares glow like lit windows.
/// The profile square's five lights (prototype EditProfile): a radial
/// gradient, light to deep, and the glow around it. Data colors, like
/// `HabitColor`: the same at any hour.
abstract final class SquareLightColors {
  static const List<Color> amber = [
    Color(0xFFFFE9B8),
    Color(0xFFEDB868),
    Color(0xFFE0892F),
    Color(0xFFB4531B),
  ];
  static const List<Color> coral = [
    Color(0xFFFFD2C4),
    Color(0xFFF2603E),
    Color(0xFFB9321A),
  ];
  static const List<Color> green = [
    Color(0xFFD9F7E2),
    Color(0xFF6FE39A),
    Color(0xFF1E8A3E),
  ];
  static const List<Color> blue = [
    Color(0xFFD6ECFB),
    Color(0xFF5BB8EE),
    Color(0xFF1D4ED8),
  ];
  static const List<Color> violet = [
    Color(0xFFEDE4FF),
    Color(0xFFA78BFA),
    Color(0xFF6D3FD6),
  ];

  static const Color amberGlow = Color(0x99ED963C);
  static const Color coralGlow = Color(0x8CE8472A);
  static const Color greenGlow = Color(0x803CCF6E);
  static const Color blueGlow = Color(0x802AA8E8);
  static const Color violetGlow = Color(0x808B5CF6);
}

/// Streak freezes (prototype StreakBroken): ice blue. Data colors, like
/// `MoodColors`: a frozen day looks the same at any hour.
abstract final class FreezeColors {
  /// Fill of a frozen day, and of the freeze option's icon tile.
  static const Color ice = Color(0xFFDCEBF7);

  /// Outline of a frozen day, and the snowflake.
  static const Color iceInk = Color(0xFF1D4ED8);

  /// "Start fresh": the restart option's icon tile and icon.
  static const Color fresh = Color(0xFFFBEFD9);
  static const Color freshInk = Color(0xFF9A4A16);
}

/// The five moods' dots on the night "How was today?" (prototype Night),
/// dim to bright. Data colors, like `HabitColor`: the same at any hour.
abstract final class MoodColors {
  static const Color rough = Color(0xFF4A443A);
  static const Color meh = Color(0xFF8A6A44);
  static const Color okay = Color(0xFFC08A45);
  static const Color good = Color(0xFFEDB868);
  static const Color great = Color(0xFFF0603F);

  /// Behind the chosen mood (prototype Night: warm, a step above surface).
  static const Color selectedBackground = Color(0xFF2A2219);

  /// Soft glow around the chosen mood's dot.
  static const Color glow = Color(0x99EDB868);
}

/// The two little friends' grids on EmptyFeed (prototype): one soft coral,
/// one soft green. Data colors, like `HabitColor`: the same at any hour.
abstract final class FriendsPreviewColors {
  static const Color coral = Color(0xFFF2A08E);
  static const Color green = Color(0xFFA8D5B5);
}

/// The cold-start Splash (prototype): darker than the night background, the
/// same at any hour. The native launch screens use [background] too
/// (`LaunchScreen.storyboard`, `launch_background.xml`), so nothing flashes.
abstract final class SplashColors {
  static const Color background = Color(0xFF0E0D0A);

  /// Under the app icon tile: black at 60 %.
  static const Color tileShadow = Color(0x99000000);
}

abstract final class GridColors {
  static const Color empty = Color(0xFFDDD8D0);
  static const Color glow1 = Color(0xFFF3DDB5);
  static const Color glow2 = Color(0xFFEDB868);
  static const Color glow3 = Color(0xFFE0892F);
  static const Color glow4 = Color(0xFFB4531B);

  /// Soft outer glow on the brightest squares (Tokens board / Home:
  /// `0 0 6px rgba(224,137,47,0.55)`).
  static const Color glow = Color(0x8CE0892F);

  /// Not in the plan: empty squares at night — dim, but a step lighter than
  /// the night cards (#26231C) so they don't disappear into them. Placeholder
  /// until the Tokens board defines it.
  static const Color emptyNight = Color(0xFF3B372E);
}

/// The habit colors offered in CreateHabit (prototype), stored on the habit
/// as `#RRGGBB`. Order is the order shown; the first is the default.
enum HabitColor {
  coral(Color(0xFFE8472A)),
  orange(Color(0xFFF38D33)),
  yellow(Color(0xFFFBC433)),
  green(Color(0xFF3CCF6E)),
  blue(Color(0xFF2AA8E8)),
  purple(Color(0xFF8B5CF6)),
  pink(Color(0xFFF472B6)),
  teal(Color(0xFF14B8A6))
  ;

  const HabitColor(this.color);

  final Color color;

  /// `#RRGGBB`, as stored in `habits.color`.
  String get hex {
    final rgb = color.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  /// The option matching a stored hex, if any.
  static HabitColor? fromHex(String hex) =>
      values.where((c) => c.hex == hex.toUpperCase()).firstOrNull;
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

  /// 12 px — gaps between related items (prototype screens).
  static const double smd = 12;

  static const double md = 16;

  /// 20 px — card and sheet padding (prototype screens).
  static const double mlg = 20;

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

  /// Swatches and day toggles (CreateHabit).
  static const double smd = 12;

  /// Raised content cards (Home grid card, CreateHabit name card).
  static const double card = 20;

  /// Grouped rows (Settings sections).
  static const double group = 18;

  /// Top corners of bottom sheets (ErrorState).
  static const double sheet = 28;
}

/// Control heights from the prototype screens.
abstract final class ControlSizes {
  /// Large pill buttons and text fields.
  static const double large = 56;

  /// Paired / secondary pill buttons.
  static const double medium = 52;

  /// Minimum touch target and round icon buttons.
  static const double touch = 44;
}

/// Contribution grid geometry from the v1 prototype (Home: 12 px squares,
/// 3 px gaps; HabitDetail 9 px; Profile 8 px). 53 weeks per PROJECT_PLAN.md M2.
abstract final class GridMetrics {
  static const double cellSize = 12;
  static const double cellGap = 3;

  /// Corner radius as a fraction of the square (12 → 3 px, 8 → 2 px).
  static const double cornerRatio = 0.25;

  static const int weeks = 53;
  static const int daysPerWeek = 7;
}
