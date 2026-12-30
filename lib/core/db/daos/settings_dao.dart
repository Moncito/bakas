import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/settings.dart';
import 'package:drift/drift.dart';

part 'settings_dao.g.dart';

/// Keys stored in the [Settings] table.
abstract final class SettingsKeys {
  /// The app language chosen in onboarding, e.g. `en` or `fil`.
  static const String language = 'language';

  /// Whether the daily reminder is on: `true` or `false` (off if unset).
  static const String reminderEnabled = 'reminder.enabled';

  /// Settings › "Share anonymous usage": `false` turns analytics and crash
  /// reports off (on if unset).
  static const String analyticsEnabled = 'analytics.enabled';

  /// The daily reminder's time, `HH:mm` (6:00 if unset).
  static const String reminderTime = 'reminder.time';

  /// Settings › "Low-data mode": `false` lets shared photos upload on mobile
  /// data too (on if unset: Wi-Fi only).
  static const String lowDataMode = 'lowData.enabled';

  /// Settings › "Friends' activity": `true` or `false` (off if unset).
  static const String friendsActivity = 'friendsActivity.enabled';

  /// The one-time offer of "Friends' activity": `due` after the first
  /// shared photo, `done` once made.
  static const String friendsActivityPrompt = 'friendsActivity.prompt';

  /// Settings › "On this day": `true` or `false` (off if unset).
  static const String onThisDay = 'onThisDay.enabled';

  /// The one-time offer of "On this day" notifications: `due` after a day
  /// was first opened from the card, `done` once made.
  static const String onThisDayPrompt = 'onThisDay.prompt';

  /// The days "a month ago" notifications came or are scheduled for,
  /// `yyyy-MM-dd,yyyy-MM-dd` (at most one a week).
  static const String onThisDayMonthNotices = 'onThisDay.monthNotices';

  /// This phone's Firebase Installation ID while the server may have it;
  /// empty otherwise.
  static const String pushFid = 'push.fid';

  /// `true` once voice notes were explained, before the microphone prompt.
  static const String voiceExplained = 'voice.explained';

  /// `true` once places were explained, before the location prompt.
  static const String placeExplained = 'place.explained';
}

/// Reads and writes device-only preferences.
@DriftAccessor(tables: [Settings])
class SettingsDao extends DatabaseAccessor<AppDatabase>
    with _$SettingsDaoMixin {
  SettingsDao(super.attachedDatabase);

  /// The value stored under [key], or null; follows every change.
  Stream<String?> watchValue(String key) {
    final query = select(settings)..where((s) => s.key.equals(key));
    return query.watchSingleOrNull().map((row) => row?.value);
  }

  /// The value stored under [key] now, or null.
  Future<String?> value(String key) async {
    final query = select(settings)..where((s) => s.key.equals(key));
    return (await query.getSingleOrNull())?.value;
  }

  /// Stores [value] under [key] unless it already has one.
  Future<void> setIfUnset(String key, String value) => into(settings).insert(
    SettingsCompanion.insert(key: key, value: value),
    mode: InsertMode.insertOrIgnore,
  );

  /// Stores [value] under [key], replacing any earlier value.
  Future<void> setValue(String key, String value) => into(
    settings,
  ).insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));
}
