import 'package:flutter/painting.dart';

/// Bakas design tokens (PROJECT_PLAN.md §3).
///
/// M0 only defines what the placeholder screen needs. The full day/night
/// palette, grid scale and typography arrive with the M1 theme task.
abstract final class BakasColors {
  /// App background, warm paper.
  static const Color background = Color(0xFFF7F4EF);

  /// Primary text.
  static const Color ink = Color(0xFF111008);

  /// Primary actions.
  static const Color accent = Color(0xFFE8472A);
}
