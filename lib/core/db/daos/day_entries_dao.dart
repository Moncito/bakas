import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/db/tables/day_entries.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:drift/drift.dart';

part 'day_entries_dao.g.dart';

/// Reads and writes the nightly "How was today?" entries.
@DriftAccessor(tables: [DayEntries])
class DayEntriesDao extends DatabaseAccessor<AppDatabase>
    with _$DayEntriesDaoMixin {
  DayEntriesDao(super.attachedDatabase);

  /// The user's entry for [date], or null; follows every change.
  Stream<DayEntryRow?> watchEntry(String userId, LocalDate date) {
    final query = select(dayEntries)
      ..where((e) => e.userId.equals(userId) & e.date.equals(date.iso));
    return query.watchSingleOrNull();
  }

  /// Saves how [date] felt, replacing an earlier answer for that day. An
  /// empty [line] is stored as none.
  Future<void> saveEntry({
    required String userId,
    required LocalDate date,
    required Mood mood,
    String? line,
    DateTime? now,
  }) async {
    final timestamp = (now ?? DateTime.now()).toUtc();
    final text = line?.trim();
    await into(dayEntries).insert(
      DayEntriesCompanion.insert(
        userId: userId,
        date: date.iso,
        mood: mood,
        line: Value(text == null || text.isEmpty ? null : text),
        createdAt: timestamp,
        updatedAt: timestamp,
      ),
      onConflict: DoUpdate(
        (old) => DayEntriesCompanion(
          mood: Value(mood),
          line: Value(text == null || text.isEmpty ? null : text),
          updatedAt: Value(timestamp),
        ),
      ),
    );
  }
}
