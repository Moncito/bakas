import 'package:bakas/core/theme/palette.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:flutter/material.dart';

/// Day and night [ThemeData] built from the Bakas tokens.
abstract final class AppTheme {
  static final ThemeData day = _build(BakasPalette.day, Brightness.light);
  static final ThemeData night = _build(BakasPalette.night, Brightness.dark);

  static ThemeData _build(BakasPalette p, Brightness brightness) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: p.accent,
      onPrimary: DayColors.surfaceRaised,
      primaryContainer: p.accentSoft,
      onPrimaryContainer: p.ink,
      secondary: p.inkSecondary,
      onSecondary: p.background,
      error: p.accent,
      onError: DayColors.surfaceRaised,
      surface: p.background,
      onSurface: p.ink,
      onSurfaceVariant: p.inkSecondary,
      surfaceContainerLowest: p.background,
      surfaceContainerLow: p.surface,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surfaceRaised,
      surfaceContainerHighest: p.surfaceRaised,
      outline: p.border,
      outlineVariant: p.border,
      shadow: p.shadow,
    );
    final textTheme = bakasTextTheme(p.ink);

    return ThemeData(
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.background,
      canvasColor: p.background,
      dividerColor: p.border,
      fontFamily: FontFamilies.inter,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: p.background,
        foregroundColor: p.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: textTheme.titleMedium,
      ),
      // Short confirmations ("Bea is blocked."): ink pill over the content.
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.ink,
        contentTextStyle: textTheme.bodyMedium!.copyWith(color: p.background),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
        ),
      ),
      extensions: [p, BakasTextStyles.forInk(p.ink)],
    );
  }
}

/// Short access to the Bakas theme extensions.
extension BakasThemeX on BuildContext {
  BakasPalette get palette => Theme.of(this).extension<BakasPalette>()!;

  BakasTextStyles get bakasText => Theme.of(this).extension<BakasTextStyles>()!;
}
