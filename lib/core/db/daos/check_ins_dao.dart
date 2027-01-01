import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/media/voice_note.dart';
import 'package:bakas/core/place/place.dart';
import 'package:bakas/core/place/weather.dart';
import 'package:bakas/core/utils/ids.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:drift/drift.dart';

part 'check_ins_dao.g.dart';

/// Reads and writes check-ins. One live check-in per habit per day.
@DriftAccessor(tables: [CheckIns, Habits])
class CheckInsDao extends DatabaseAccessor<AppDatabase>
    with _$CheckInsDaoMixin {
  CheckInsDao(super.attachedDatabase);

  /// Live check-ins for [habitId] between [from] and [to] (inclusive),
  /// oldest first — the data behind a habit's grid.
  Stream<List<CheckInRow>> watchCheckIns(
    String habitId, {
    required LocalDate from,
    required LocalDate to,
  }) {
    final query = select(checkIns)
      ..where(
        (c) =>
            c.habitId.equals(habitId) &
            c.deletedAt.isNull() &
            c.frozen.equals(false) &
            c.checkedDate.isBetweenValues(from.iso, to.iso),
      )
      ..orderBy([(c) => OrderingTerm.asc(c.checkedDate)]);
    return query.watch();
  }

  /// Every live check-in of the user between [from] and [to] (inclusive),
  /// across all habits — the data behind the Home grid and stats.
  Stream<List<CheckInRow>> watchUserCheckIns(
    String userId, {
    required LocalDate from,
    required LocalDate to,
  }) {
    final query = select(checkIns)
      ..where(
        (c) =>
            c.userId.equals(userId) &
            c.deletedAt.isNull() &
            c.frozen.equals(false) &
            c.checkedDate.isBetweenValues(from.iso, to.iso),
      );
    return query.watch();
  }

  /// Every live check-in of the user on [date] — the data behind a Day.
  Stream<List<CheckInRow>> watchDay(String userId, LocalDate date) {
    final query = select(checkIns)
      ..where(
        (c) =>
            c.userId.equals(userId) &
            c.checkedDate.equals(date.iso) &
            c.deletedAt.isNull() &
            c.frozen.equals(false),
      );
    return query.watch();
  }

  /// The day of the user's first live check-in, or null before any — the
  /// start of Memories (and whether there is anything to look back on).
  Stream<LocalDate?> watchFirstCheckInDate(String userId) {
    final first = checkIns.checkedDate.min();
    final query = selectOnly(checkIns)
      ..addColumns([first])
      ..where(
        checkIns.userId.equals(userId) &
            checkIns.deletedAt.isNull() &
            checkIns.frozen.equals(false),
      );
    return query.watchSingle().map((row) {
      final iso = row.read(first);
      return iso == null ? null : LocalDate.parse(iso);
    });
  }

  /// Every live check-in of the user on [date] with its habit, in the order
  /// they were made — the data behind the Day screen. Archived habits are
  /// kept (their days still happened); deleted ones are not.
  Stream<List<(CheckInRow, HabitRow)>> watchDayWithHabits(
    String userId,
    LocalDate date,
  ) {
    final query =
        select(checkIns).join([
            innerJoin(habits, habits.id.equalsExp(checkIns.habitId)),
          ])
          ..where(
            checkIns.userId.equals(userId) &
                checkIns.checkedDate.equals(date.iso) &
                checkIns.deletedAt.isNull() &
                checkIns.frozen.equals(false) &
                habits.deletedAt.isNull(),
          )
          ..orderBy([OrderingTerm.asc(checkIns.createdAt)]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          (row.readTable(checkIns), row.readTable(habits)),
      ],
    );
  }

  /// Every day [userId] left something on (a check-in or an imported
  /// photo), by `yyyy-MM-dd`: whether it has a photo, a note or a voice
  /// note, and whether it was marked Rough — on a check-in or in "How was
  /// today?". Live; behind the "On this day" notifications.
  Stream<Map<String, ({bool keepsake, bool rough})>> watchPastDays(
    String userId,
  ) {
    final db = attachedDatabase;
    return customSelect(
      '''
      SELECT day, MAX(keepsake) AS keepsake,
        MAX(rough) OR EXISTS (
          SELECT 1 FROM day_entries e
          WHERE e.user_id = ?1 AND e.date = day AND e.mood = ?2
        ) AS rough
      FROM (
        SELECT c.checked_date AS day,
          (TRIM(COALESCE(c.note, '')) <> '' OR c.photo_path IS NOT NULL
            OR c.voice_path IS NOT NULL) AS keepsake,
          COALESCE(c.mood = ?2, 0) AS rough
        FROM check_ins c JOIN habits h ON h.id = c.habit_id
        WHERE c.user_id = ?1 AND c.deleted_at IS NULL AND c.frozen = 0
          AND h.deleted_at IS NULL
        UNION ALL
        SELECT date, 1, 0 FROM imported_photos WHERE user_id = ?1
      )
      GROUP BY day
      ''',
      variables: [
        Variable.withString(userId),
        Variable.withInt(Mood.rough.index),
      ],
      readsFrom: {checkIns, habits, db.importedPhotos, db.dayEntries},
    ).watch().map(
      (rows) => {
        for (final row in rows)
          row.read<String>('day'): (
            keepsake: row.read<bool>('keepsake'),
            rough: row.read<bool>('rough'),
          ),
      },
    );
  }

  /// The stored voice note's path of [habitId] on [date], if any — even of
  /// an undone check-in, whose fields come back when it's checked in again.
  Future<String?> voicePathOf(String habitId, LocalDate date) =>
      (select(checkIns)..where(
            (c) => c.habitId.equals(habitId) & c.checkedDate.equals(date.iso),
          ))
          .map((c) => c.voicePath)
          .getSingleOrNull();

  /// Checks in [habitId] on [date] and returns the check-in id.
  ///
  /// Checking in again on the same day updates that day's check-in (and
  /// revives it if it was undone) instead of creating a duplicate. Fields
  /// passed as null keep their saved value, so a quick check-in from Home
  /// never wipes a note written earlier.
  Future<String> checkIn({
    required String habitId,
    required String userId,
    required LocalDate date,
    String? note,
    String? photoPath,
    VoiceNote? voice,
    Mood? mood,
    CheckInPlace? place,
    DateTime? now,
  }) {
    final timestamp = (now ?? DateTime.now()).toUtc();
    return transaction(() async {
      final existing =
          await (select(checkIns)..where(
                (c) =>
                    c.habitId.equals(habitId) & c.checkedDate.equals(date.iso),
              ))
              .getSingleOrNull();

      if (existing != null) {
        await (update(checkIns)..where((c) => c.id.equals(existing.id))).write(
          CheckInsCompanion(
            note: Value.absentIfNull(note),
            photoPath: Value.absentIfNull(photoPath),
            voicePath: Value.absentIfNull(voice?.path),
            voiceMs: Value.absentIfNull(voice?.length.inMilliseconds),
            voiceLevels: Value.absentIfNull(voice?.storedLevels),
            mood: Value.absentIfNull(mood),
            deletedAt: const Value(null),
            // A real check-in on a frozen day replaces the freeze.
            frozen: const Value(false),
            updatedAt: Value(timestamp),
          ),
        );
        if (place != null) await setPlace(existing.id, place, now: timestamp);
        return existing.id;
      }

      final id = newId();
      await into(checkIns).insert(
        CheckInsCompanion.insert(
          id: id,
          habitId: habitId,
          userId: userId,
          checkedDate: date.iso,
          note: Value(note),
          photoPath: Value(photoPath),
          voicePath: Value(voice?.path),
          voiceMs: Value(voice?.length.inMilliseconds),
          voiceLevels: Value(voice?.storedLevels),
          mood: Value(mood),
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
      if (place != null) await setPlace(id, place, now: timestamp);
      return id;
    });
  }

  /// Sets where the check-in [id] was made, replacing an earlier place and
  /// its weather. Device-only, so it isn't a change to sync.
  Future<void> setPlace(String id, CheckInPlace place, {DateTime? now}) =>
      (update(checkIns)..where((c) => c.id.equals(id))).write(
        CheckInsCompanion(
          placeName: Value(place.name),
          placeLat: Value(place.latitude),
          placeLng: Value(place.longitude),
          placeAt: Value((now ?? DateTime.now()).toUtc()),
          weatherCode: const Value(null),
          weatherTemp: const Value(null),
        ),
      );

  /// The user's live check-ins with a place added after [since] whose name
  /// or weather is still to be looked up, newest first.
  Future<List<CheckInRow>> missingContext(
    String userId, {
    required DateTime since,
  }) =>
      (select(checkIns)
            ..where(
              (c) =>
                  c.userId.equals(userId) &
                  c.deletedAt.isNull() &
                  c.placeLat.isNotNull() &
                  c.placeLng.isNotNull() &
                  c.placeAt.isBiggerOrEqualValue(since.toUtc()) &
                  (c.placeName.isNull() | c.weatherCode.isNull()),
            )
            ..orderBy([(c) => OrderingTerm.desc(c.placeAt)]))
          .get();

  /// Names the place added to [id] at [at] (a newer place is left alone).
  Future<void> setPlaceName(
    String id, {
    required DateTime at,
    required String name,
  }) => (update(checkIns)..where((c) => c.id.equals(id) & c.placeAt.equals(at)))
      .write(CheckInsCompanion(placeName: Value(name)));

  /// Saves the weather for the place added to [id] at [at].
  Future<void> setWeather(
    String id, {
    required DateTime at,
    required Weather weather,
  }) => (update(checkIns)..where((c) => c.id.equals(id) & c.placeAt.equals(at)))
      .write(
        CheckInsCompanion(
          weatherCode: Value(weather.code),
          weatherTemp: Value(weather.celsius),
        ),
      );

  /// The user's live streak freezes between [from] and [to] (inclusive) —
  /// days that keep a streak going without being lit.
  Stream<List<CheckInRow>> watchFrozen(
    String userId, {
    required LocalDate from,
    required LocalDate to,
  }) {
    final query = select(checkIns)
      ..where(
        (c) =>
            c.userId.equals(userId) &
            c.deletedAt.isNull() &
            c.frozen.equals(true) &
            c.checkedDate.isBetweenValues(from.iso, to.iso),
      );
    return query.watch();
  }

  /// Covers [date] for [habitId] with a streak freeze. A day already
  /// checked in stays a real check-in.
  Future<void> freeze({
    required String habitId,
    required String userId,
    required LocalDate date,
    DateTime? now,
  }) {
    final timestamp = (now ?? DateTime.now()).toUtc();
    return transaction(() async {
      final existing =
          await (select(checkIns)..where(
                (c) =>
                    c.habitId.equals(habitId) & c.checkedDate.equals(date.iso),
              ))
              .getSingleOrNull();
      if (existing != null) {
        if (existing.deletedAt == null && !existing.frozen) return;
        await (update(checkIns)..where((c) => c.id.equals(existing.id))).write(
          CheckInsCompanion(
            frozen: const Value(true),
            deletedAt: const Value(null),
            updatedAt: Value(timestamp),
          ),
        );
        return;
      }
      await into(checkIns).insert(
        CheckInsCompanion.insert(
          id: newId(),
          habitId: habitId,
          userId: userId,
          checkedDate: date.iso,
          frozen: const Value(true),
          createdAt: timestamp,
          updatedAt: timestamp,
        ),
      );
    });
  }

  /// Undoes the check-in for [habitId] on [date], if there is one, and
  /// takes back its photo if it was shared.
  Future<void> undoCheckIn({
    required String habitId,
    required LocalDate date,
    DateTime? now,
  }) async {
    final timestamp = (now ?? DateTime.now()).toUtc();
    await transaction(() async {
      final undone =
          await (update(checkIns)..where(
                (c) =>
                    c.habitId.equals(habitId) &
                    c.checkedDate.equals(date.iso) &
                    c.deletedAt.isNull() &
                    c.frozen.equals(false),
              ))
              .writeReturning(
                CheckInsCompanion(
                  deletedAt: Value(timestamp),
                  updatedAt: Value(timestamp),
                ),
              );
      for (final checkIn in undone) {
        await attachedDatabase.sharedPhotosDao.stopSharing(
          userId: checkIn.userId,
          habitId: habitId,
          date: date,
          now: timestamp,
        );
      }
    });
  }
}
