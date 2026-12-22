import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/db/tables/sync_columns.dart';
import 'package:drift/drift.dart';

/// How a day felt (prototype CheckIn: Rough · Meh · Okay · Good · Great).
///
/// Stored by index, so the order must never change; add new values at the
/// end only.
enum Mood { rough, meh, okay, good, great }

/// Check-ins — one per habit per day (PROJECT_PLAN.md §5.2).
///
/// `note`, `photoPath`, the voice note and `mood` are private and stay on
/// the device (§5.1); only the fact that the day was checked in is synced.
/// The one exception is a photo the user chooses to share with friends: it's
/// queued in `SharedPhotos` and uploaded from there.
@DataClassName('CheckInRow')
class CheckIns extends Table with SyncColumns {
  TextColumn get habitId => text().references(Habits, #id)();

  TextColumn get userId => text()();

  /// The local calendar day, `yyyy-MM-dd` (see `LocalDate`).
  TextColumn get checkedDate => text()();

  /// Private note. Never synced.
  TextColumn get note => text().nullable()();

  /// Path of the photo in app storage. Never synced (a copy goes up only
  /// when the user shares it, see `SharedPhotos`).
  TextColumn get photoPath => text().nullable()();

  /// How the day felt. Private, never synced. Added in schema v2.
  IntColumn get mood => intEnum<Mood>().nullable()();

  /// Path of the voice note in app storage (`voice/<uuid>.m4a`). Private,
  /// never synced. Set together with [voiceMs] and [voiceLevels] (see
  /// `VoiceNote`). Added in schema v12.
  TextColumn get voicePath => text().nullable()();

  /// How long the voice note is, in milliseconds. Never synced.
  IntColumn get voiceMs => integer().nullable()();

  /// The voice note's waveform, one digit (0–9) per bar. Never synced.
  TextColumn get voiceLevels => text().nullable()();

  /// A streak freeze: keeps the habit's streak going but isn't a day lit
  /// (decided Dec 2026: one a month across all habits). Synced.
  BoolColumn get frozen => boolean().withDefault(const Constant(false))();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {habitId, checkedDate},
  ];
}
