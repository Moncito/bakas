import 'package:bakas/core/theme/tokens.dart';
import 'package:flutter/material.dart';

/// Builds the app's [ThemeData]. Night mode is added in M1.
abstract final class AppTheme {
  static ThemeData get day {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: BakasColors.accent,
      primary: BakasColors.accent,
      surface: BakasColors.background,
      onSurface: BakasColors.ink,
    );
    return ThemeData(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: BakasColors.background,
    );
  }
}
