import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/network/network_status.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Settings › DATA › "Low-data mode" (on unless turned off; PROJECT_PLAN.md
/// §6.3): shared photos upload only on Wi-Fi. Photos are always saved small,
/// so this is only about *when* they upload. Device-wide, like the app
/// language.
final StreamProvider<bool> lowDataModeProvider = StreamProvider<bool>(
  (ref) => ref
      .watch(appDatabaseProvider)
      .settingsDao
      .watchValue(SettingsKeys.lowDataMode)
      .map(_isOn),
);

bool _isOn(String? value) => value != 'false';

/// Whether low-data mode is on, read straight from [db] (for sync, which
/// runs outside widgets).
Future<bool> readLowDataMode(AppDatabase db) async =>
    _isOn(await db.settingsDao.watchValue(SettingsKeys.lowDataMode).first);

/// Turns low-data mode on or off.
Future<void> setLowDataMode(WidgetRef ref, {required bool on}) => ref
    .read(appDatabaseProvider)
    .settingsDao
    .setValue(SettingsKeys.lowDataMode, '$on');

/// The Wi-Fi gate: whether shared photos may upload now. With low-data
/// mode on, only on Wi-Fi (anything else may cost mobile data).
bool sharedPhotosMayUpload({
  required bool lowDataMode,
  required NetworkKind network,
}) => !lowDataMode || network.isWifi;
