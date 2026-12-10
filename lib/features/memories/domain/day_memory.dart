import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:flutter/foundation.dart';

/// When in the day something happened, for the Day title ("A Thursday
/// evening").
enum PartOfDay {
  /// 05:00–11:59.
  morning,

  /// 12:00–16:59.
  afternoon,

  /// 17:00–21:59.
  evening,

  /// 22:00–04:59.
  night
  ;

  /// The part of the day of a local [time].
  static PartOfDay of(DateTime time) => switch (time.hour) {
    >= 5 && < 12 => morning,
    >= 12 && < 17 => afternoon,
    >= 17 && < 22 => evening,
    _ => night,
  };
}

/// A photo left on a day, with when it was left (local time).
typedef DayPhoto = ({String path, DateTime time});

/// A note left on a day, with the habit it was left for.
typedef DayNote = ({String text, String habitName});

/// Everything left on one day, merged across habits (prototype Day).
///
/// Several habits can be checked in on one day, each with its own photo,
/// note and mood; the Day screen shows them as one day: every photo in one
/// carousel, every note on its own card, each distinct mood once.
@immutable
class DayMemory {
  const DayMemory({
    required this.habits,
    required this.photos,
    required this.notes,
    required this.moods,
    required this.lastTime,
  });

  /// Merges a day's check-ins (oldest first, each with its habit).
  factory DayMemory.from(List<(CheckInRow, HabitRow)> entries) {
    final moods = <Mood>[];
    for (final (checkIn, _) in entries) {
      if (checkIn.mood case final mood? when !moods.contains(mood)) {
        moods.add(mood);
      }
    }
    return DayMemory(
      habits: [for (final (_, habit) in entries) habit],
      photos: [
        for (final (checkIn, _) in entries)
          if (checkIn.photoPath case final path?)
            (path: path, time: checkIn.createdAt.toLocal()),
      ],
      notes: [
        for (final (checkIn, habit) in entries)
          if (checkIn.note?.trim() case final text? when text.isNotEmpty)
            (text: text, habitName: habit.name),
      ],
      moods: moods,
      lastTime: entries.isEmpty ? null : entries.last.$1.createdAt.toLocal(),
    );
  }

  /// The habits checked in, in check-in order.
  final List<HabitRow> habits;
  final List<DayPhoto> photos;
  final List<DayNote> notes;

  /// Distinct moods, in check-in order.
  final List<Mood> moods;

  /// When the last check-in was made (local), or null on an empty day.
  final DateTime? lastTime;

  /// Nothing was checked in on this day.
  bool get isEmpty => habits.isEmpty;

  /// The part of the day of the last check-in, for the title.
  PartOfDay? get partOfDay => lastTime == null ? null : PartOfDay.of(lastTime!);
}
