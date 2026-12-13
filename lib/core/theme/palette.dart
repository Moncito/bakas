import 'package:bakas/core/theme/tokens.dart';
import 'package:flutter/material.dart';

/// Bakas color roles for the current theme (day or night).
///
/// Read with `context.palette.surface`. Material widgets get the same colors
/// through the `ColorScheme` built in `app_theme.dart`.
@immutable
class BakasPalette extends ThemeExtension<BakasPalette> {
  const BakasPalette({
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.ink,
    required this.inkSecondary,
    required this.inkTertiary,
    required this.border,
    required this.accent,
    required this.accentSoft,
    required this.shadow,
    required this.inkBody,
    required this.accentInk,
    required this.onAccentInk,
    required this.switchThumb,
    required this.onAccent,
    required this.handle,
    required this.scrim,
    required this.success,
    required this.successInk,
    required this.gridEmpty,
    required this.glow1,
    required this.glow2,
    required this.glow3,
    required this.glow4,
    required this.gridGlow,
    required this.memoryBackground,
    required this.memoryChip,
    required this.memoryCard,
    required this.onMemoryCard,
  });

  static const BakasPalette day = BakasPalette(
    background: DayColors.background,
    surface: DayColors.surface,
    surfaceRaised: DayColors.surfaceRaised,
    ink: DayColors.ink,
    inkSecondary: DayColors.inkSecondary,
    inkTertiary: DayColors.inkTertiary,
    border: DayColors.border,
    accent: DayColors.accent,
    accentSoft: DayColors.accentSoft,
    shadow: DayColors.shadow,
    inkBody: DayColors.inkBody,
    accentInk: DayColors.accentInk,
    onAccentInk: DayColors.onAccentInk,
    switchThumb: DayColors.switchThumb,
    onAccent: DayColors.onAccent,
    handle: DayColors.handle,
    scrim: DayColors.scrim,
    success: DayColors.success,
    successInk: DayColors.successInk,
    gridEmpty: GridColors.empty,
    glow1: GridColors.glow1,
    glow2: GridColors.glow2,
    glow3: GridColors.glow3,
    glow4: GridColors.glow4,
    gridGlow: GridColors.glow,
    memoryBackground: DayColors.memoryBackground,
    memoryChip: DayColors.memoryChip,
    memoryCard: DayColors.memoryCard,
    onMemoryCard: DayColors.onMemoryCard,
  );

  static const BakasPalette night = BakasPalette(
    background: NightColors.background,
    surface: NightColors.surface,
    surfaceRaised: NightColors.surfaceRaised,
    ink: NightColors.ink,
    inkSecondary: NightColors.inkSecondary,
    inkTertiary: NightColors.inkTertiary,
    border: NightColors.border,
    accent: NightColors.accent,
    accentSoft: NightColors.accentSoft,
    shadow: NightColors.shadow,
    inkBody: NightColors.inkBody,
    accentInk: NightColors.accentInk,
    onAccentInk: NightColors.onAccentInk,
    switchThumb: NightColors.switchThumb,
    onAccent: NightColors.onAccent,
    handle: NightColors.handle,
    scrim: NightColors.scrim,
    success: NightColors.success,
    successInk: NightColors.successInk,
    gridEmpty: GridColors.emptyNight,
    glow1: GridColors.glow1,
    glow2: GridColors.glow2,
    glow3: GridColors.glow3,
    glow4: GridColors.glow4,
    gridGlow: GridColors.glow,
    memoryBackground: NightColors.memoryBackground,
    memoryChip: NightColors.memoryChip,
    memoryCard: NightColors.memoryCard,
    onMemoryCard: NightColors.onMemoryCard,
  );

  final Color background;
  final Color surface;
  final Color surfaceRaised;
  final Color ink;
  final Color inkSecondary;
  final Color inkTertiary;
  final Color border;
  final Color accent;
  final Color accentSoft;
  final Color shadow;

  /// Body copy under headings — softer than [ink], stronger than
  /// [inkSecondary].
  final Color inkBody;

  /// Accent for text and destructive actions.
  final Color accentInk;

  /// Text on a filled [accentInk] button ("Delete forever").
  final Color onAccentInk;

  /// The knob of an on/off switch (Settings).
  final Color switchThumb;

  /// Text and icons on [accent] fills.
  final Color onAccent;

  /// Bottom-sheet drag handle.
  final Color handle;

  /// Backdrop behind sheets and dialogs.
  final Color scrim;

  /// Positive status icons ("Available").
  final Color success;

  /// Positive status text.
  final Color successInk;

  final Color gridEmpty;
  final Color glow1;
  final Color glow2;
  final Color glow3;
  final Color glow4;

  /// Glow behind level-4 squares.
  final Color gridGlow;

  /// Behind a remembered day (Day screen).
  final Color memoryBackground;

  /// Chips on [memoryBackground] (mood).
  final Color memoryChip;

  /// The "On this day" card (Memories).
  final Color memoryCard;

  /// Text on [memoryCard].
  final Color onMemoryCard;

  /// Grid color for an activity [level]: 0 = empty, 1–4 = glow1–glow4.
  /// Values outside 0–4 are clamped.
  Color gridLevel(int level) => switch (level) {
    <= 0 => gridEmpty,
    1 => glow1,
    2 => glow2,
    3 => glow3,
    _ => glow4,
  };

  @override
  BakasPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceRaised,
    Color? ink,
    Color? inkSecondary,
    Color? inkTertiary,
    Color? border,
    Color? accent,
    Color? accentSoft,
    Color? shadow,
    Color? inkBody,
    Color? accentInk,
    Color? onAccentInk,
    Color? switchThumb,
    Color? onAccent,
    Color? handle,
    Color? scrim,
    Color? success,
    Color? successInk,
    Color? gridEmpty,
    Color? glow1,
    Color? glow2,
    Color? glow3,
    Color? glow4,
    Color? gridGlow,
    Color? memoryBackground,
    Color? memoryChip,
    Color? memoryCard,
    Color? onMemoryCard,
  }) {
    return BakasPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      ink: ink ?? this.ink,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkTertiary: inkTertiary ?? this.inkTertiary,
      border: border ?? this.border,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      shadow: shadow ?? this.shadow,
      inkBody: inkBody ?? this.inkBody,
      accentInk: accentInk ?? this.accentInk,
      onAccentInk: onAccentInk ?? this.onAccentInk,
      switchThumb: switchThumb ?? this.switchThumb,
      onAccent: onAccent ?? this.onAccent,
      handle: handle ?? this.handle,
      scrim: scrim ?? this.scrim,
      success: success ?? this.success,
      successInk: successInk ?? this.successInk,
      gridEmpty: gridEmpty ?? this.gridEmpty,
      glow1: glow1 ?? this.glow1,
      glow2: glow2 ?? this.glow2,
      glow3: glow3 ?? this.glow3,
      glow4: glow4 ?? this.glow4,
      gridGlow: gridGlow ?? this.gridGlow,
      memoryBackground: memoryBackground ?? this.memoryBackground,
      memoryChip: memoryChip ?? this.memoryChip,
      memoryCard: memoryCard ?? this.memoryCard,
      onMemoryCard: onMemoryCard ?? this.onMemoryCard,
    );
  }

  @override
  BakasPalette lerp(BakasPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return BakasPalette(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceRaised: mix(surfaceRaised, other.surfaceRaised),
      ink: mix(ink, other.ink),
      inkSecondary: mix(inkSecondary, other.inkSecondary),
      inkTertiary: mix(inkTertiary, other.inkTertiary),
      border: mix(border, other.border),
      accent: mix(accent, other.accent),
      accentSoft: mix(accentSoft, other.accentSoft),
      shadow: mix(shadow, other.shadow),
      inkBody: mix(inkBody, other.inkBody),
      accentInk: mix(accentInk, other.accentInk),
      onAccentInk: mix(onAccentInk, other.onAccentInk),
      switchThumb: mix(switchThumb, other.switchThumb),
      onAccent: mix(onAccent, other.onAccent),
      handle: mix(handle, other.handle),
      scrim: mix(scrim, other.scrim),
      success: mix(success, other.success),
      successInk: mix(successInk, other.successInk),
      gridEmpty: mix(gridEmpty, other.gridEmpty),
      glow1: mix(glow1, other.glow1),
      glow2: mix(glow2, other.glow2),
      glow3: mix(glow3, other.glow3),
      glow4: mix(glow4, other.glow4),
      gridGlow: mix(gridGlow, other.gridGlow),
      memoryBackground: mix(memoryBackground, other.memoryBackground),
      memoryChip: mix(memoryChip, other.memoryChip),
      memoryCard: mix(memoryCard, other.memoryCard),
      onMemoryCard: mix(onMemoryCard, other.onMemoryCard),
    );
  }
}
