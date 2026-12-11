import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/memories/domain/month_memory.dart';

/// Turning the time-dial (prototype TimeDial): clockwise goes back in time,
/// one of the dial's 12 big ticks per month, so a full turn is a year.
abstract final class TimeDial {
  /// The angle (radians) of one month on the dial.
  static const double monthAngle = 2 * math.pi / 12;

  /// Months back for a dial [angle] (radians, clockwise from today), to the
  /// nearest month and between 0 and [maxMonths].
  static int monthsBackFor(double angle, {required int maxMonths}) =>
      (angle / monthAngle).round().clamp(0, maxMonths);

  /// [angle] kept between today (0) and [maxMonths] back — a little past
  /// either end while the finger pulls, like a rubber band.
  static double clampAngle(double angle, {required int maxMonths}) {
    final max = maxMonths * monthAngle;
    const give = monthAngle / 3;
    if (angle < 0) return math.max(angle, -give);
    if (angle > max) return math.min(angle, max + give);
    return angle;
  }

  /// The signed angle (radians, clockwise positive on screen) that turns
  /// [from] onto [to], both seen from the same center. Between −π and π.
  static double turn(Offset from, Offset to) {
    if (from == Offset.zero || to == Offset.zero) return 0;
    final cross = from.dx * to.dy - from.dy * to.dx;
    final dot = from.dx * to.dx + from.dy * to.dy;
    return math.atan2(cross, dot);
  }

  /// How many months back the dial can go: to the month of [first] (the
  /// first check-in), or nowhere before any.
  static int maxMonthsBack({required LocalDate today, LocalDate? first}) {
    if (first == null) return 0;
    final months = (today.year - first.year) * 12 + (today.month - first.month);
    return math.max(0, months);
  }

  /// The day "Step into …" opens [monthsBack] months before [today]: the
  /// same day of the month, clamped in shorter months.
  static LocalDate dayFor(LocalDate today, int monthsBack) =>
      monthsBack == 0 ? today : monthsBefore(today, monthsBack);
}
