import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/utils/grid.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/memories/domain/day_memory.dart';
import 'package:flutter/foundation.dart';

/// Days in [month] of [year].
int daysInMonth(int year, int month) =>
    LocalDate.ymd(year, month + 1, 1).addDays(-1).day;

/// The first day of [date]'s month.
LocalDate monthOf(LocalDate date) => LocalDate.ymd(date.year, date.month, 1);

/// The first day of the month [months] after [month] (negative: before).
LocalDate addMonths(LocalDate month, int months) =>
    LocalDate.ymd(month.year, month.month + months, 1);

/// The same day [months] months before [date], clamped to the end of a
/// shorter month (Mar 31 → Feb 28).
LocalDate monthsBefore(LocalDate date, int months) {
  final month = addMonths(monthOf(date), -months);
  final last = daysInMonth(month.year, month.month);
  return LocalDate.ymd(month.year, month.month, date.day.clamp(1, last));
}

/// One month of the Memories calendar (prototype Memories).
@immutable
class MonthMemory {
  const MonthMemory({
    required this.counts,
    required this.photos,
    this.imported = const {},
  });

  /// Counts a month's check-ins (per day, and photos), and the photos
  /// imported per day ([imported], `yyyy-MM-dd` → photos).
  factory MonthMemory.from(
    Iterable<CheckInRow> checkIns, {
    Map<String, int> imported = const {},
  }) {
    final counts = <String, int>{};
    var photos = 0;
    for (final checkIn in checkIns) {
      counts.update(checkIn.checkedDate, (n) => n + 1, ifAbsent: () => 1);
      if (checkIn.photoPath != null) photos++;
    }
    for (final n in imported.values) {
      photos += n;
    }
    return MonthMemory(counts: counts, photos: photos, imported: imported);
  }

  /// Check-ins per day (`yyyy-MM-dd`).
  final Map<String, int> counts;

  /// Photos left this month, imported ones included.
  final int photos;

  /// Photos imported from the gallery per day (`yyyy-MM-dd`).
  final Map<String, int> imported;

  /// Days with at least one check-in.
  int get daysLit => counts.length;

  /// Grid light level (0–4) of [day], as on Home.
  int levelOf(LocalDate day) => levelForCount(counts[day.iso] ?? 0);

  /// Whether [day] holds imported photos: a memory, not a day lit.
  bool hasImported(LocalDate day) => imported.containsKey(day.iso);
}

/// How far back an "On this day" card looks.
enum OnThisDayGap { year, month, week }

/// The day an "On this day" card shows: the same day in a past year (the
/// most recent first), a month or a week ago, in that order — the first one
/// with something left on it.
@immutable
class OnThisDay {
  const OnThisDay({
    required this.gap,
    required this.date,
    required this.memory,
    this.years = 0,
  });

  final OnThisDayGap gap;

  /// How many years ago, for [OnThisDayGap.year].
  final int years;
  final LocalDate date;
  final DayMemory memory;

  /// The days to look at for [today], most wanted first, back to the year
  /// of the [first] memory.
  static List<(OnThisDayGap, LocalDate)> candidates(
    LocalDate today, {
    required LocalDate first,
  }) => [
    for (var years = 1; years <= today.year - first.year; years++)
      (OnThisDayGap.year, monthsBefore(today, 12 * years)),
    (OnThisDayGap.month, monthsBefore(today, 1)),
    (OnThisDayGap.week, today.addDays(-7)),
  ];

  /// The card's line: the day's first note, or else its habits
  /// ("Morning run · Read"). Empty on a day with only imported photos.
  String get line => memory.notes.isNotEmpty
      ? memory.notes.first.text
      : memory.habits.map((h) => h.name).join(' · ');

  /// The photo shown on the card, if the day has one.
  String? get photo => memory.photos.isEmpty ? null : memory.photos.first.path;
}
