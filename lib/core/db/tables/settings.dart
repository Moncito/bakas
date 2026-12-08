import 'package:drift/drift.dart';

/// Device-only preferences (language for now), as key–value pairs.
///
/// Not synced, so no `SyncColumns`. Keys live in `SettingsKeys`.
@DataClassName('SettingRow')
class Settings extends Table {
  TextColumn get key => text()();

  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
