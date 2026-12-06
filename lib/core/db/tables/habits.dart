import 'dart:convert';

import 'package:bakas/core/db/tables/sync_columns.dart';
import 'package:drift/drift.dart';

/// How often a habit is due. Mirrors Groove's `habits.frequency`.
enum HabitFrequency { daily, custom }

/// Habits — mirrors Groove's `public.habits` plus sync columns.
@DataClassName('HabitRow')
class Habits extends Table with SyncColumns {
  TextColumn get userId => text()();

  TextColumn get name => text().withLength(min: 1, max: 60)();

  /// Icon key from the design's icon set.
  TextColumn get icon => text()();

  /// Hex color, e.g. `#E8472A`.
  TextColumn get color => text()();

  TextColumn get frequency => textEnum<HabitFrequency>()();

  /// Weekdays for [HabitFrequency.custom], 0 = Sunday … 6 = Saturday.
  /// Null for daily habits.
  TextColumn get customDays =>
      text().map(const WeekdaysConverter()).nullable()();

  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

/// Stores weekday lists as JSON text, e.g. `[1,3,5]`.
class WeekdaysConverter extends TypeConverter<List<int>, String> {
  const WeekdaysConverter();

  @override
  List<int> fromSql(String fromDb) =>
      (jsonDecode(fromDb) as List<dynamic>).cast<int>();

  @override
  String toSql(List<int> value) => jsonEncode(value);
}
