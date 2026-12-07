import 'dart:ui';

/// Parses a stored habit color like `#E8472A` (data, not a design token).
/// Anything unparseable falls back to [fallback].
Color colorFromHex(String hex, {required Color fallback}) {
  final digits = hex.startsWith('#') ? hex.substring(1) : hex;
  final value = digits.length == 6 ? int.tryParse(digits, radix: 16) : null;
  return value == null ? fallback : Color(0xFF000000 | value);
}
