import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/settings.dart';
import 'package:drift/drift.dart';

part 'settings_dao.g.dart';

/// Keys stored in the [Settings] table.
abstract final class SettingsKeys {
  /// The app language chosen in onboarding, e.g. `en` or `fil`.
  static const String language = 'language';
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

  /// Stores [value] under [key], replacing any earlier value.
  Future<void> setValue(String key, String value) => into(
    settings,
  ).insertOnConflictUpdate(SettingsCompanion.insert(key: key, value: value));
}
