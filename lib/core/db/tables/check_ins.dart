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
/// `note`, `photoPath`, the voice note, the place and `mood` are private and
/// stay on the device (§5.1); only the fact that the day was checked in is
/// synced. The one exception is a photo the user chooses to share with
/// friends: it's queued in `SharedPhotos` and uploaded from there.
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

  /// Where it was made: the area's name ("Sampaloc"), null until the phone
  /// could look it up. Private, never synced, like the rest of the place and
  /// its weather. Added in schema v13.
  TextColumn get placeName => text().nullable()();

  /// The place's position, rounded to about 1 km (see `CheckInPlace`).
  RealColumn get placeLat => real().nullable()();

  RealColumn get placeLng => real().nullable()();

  /// When the place was added: the hour its weather is for.
  DateTimeColumn get placeAt => dateTime().nullable()();

  /// The weather there and then as a WMO code (see `Sky`), null until it
  /// could be looked up.
  IntColumn get weatherCode => integer().nullable()();

  /// The temperature there and then, in °C.
  RealColumn get weatherTemp => real().nullable()();

  /// A streak freeze: keeps the habit's streak going but isn't a day lit
  /// (decided Dec 2026: one a month across all habits). Synced.
  BoolColumn get frozen => boolean().withDefault(const Constant(false))();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {habitId, checkedDate},
  ];
}
