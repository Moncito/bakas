import 'package:bakas/core/db/app_database.steps.dart';
import 'package:bakas/core/db/daos/account_dao.dart';
import 'package:bakas/core/db/daos/check_ins_dao.dart';
import 'package:bakas/core/db/daos/day_entries_dao.dart';
import 'package:bakas/core/db/daos/habits_dao.dart';
import 'package:bakas/core/db/daos/imported_photos_dao.dart';
import 'package:bakas/core/db/daos/profiles_dao.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/db/daos/shared_photos_dao.dart';
import 'package:bakas/core/db/daos/sync_dao.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/db/tables/day_entries.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/db/tables/imported_photos.dart';
import 'package:bakas/core/db/tables/photo_removals.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/db/tables/settings.dart';
import 'package:bakas/core/db/tables/shared_photos.dart';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_database.g.dart';

/// The on-device database. The UI always reads from here (offline-first);
/// Supabase sync pushes and pulls in the background (PROJECT_PLAN.md §5.2).
@DriftDatabase(
  tables: [
    Habits,
    CheckIns,
    Settings,
    DayEntries,
    Profiles,
    ImportedPhotos,
    SharedPhotos,
    PhotoRemovals,
  ],
  daos: [
    HabitsDao,
    CheckInsDao,
    SettingsDao,
    SyncDao,
    AccountDao,
    DayEntriesDao,
    ProfilesDao,
    ImportedPhotosDao,
    SharedPhotosDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// Opens `bakas.sqlite` in the app's documents directory.
  factory AppDatabase.open() => AppDatabase(driftDatabase(name: 'bakas'));

  /// Bump when a table changes, then run
  /// `dart run drift_dev make-migrations` and write the migration step.
  @override
  int get schemaVersion => 14;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: stepByStep(
      // v2: private mood on check-ins (CheckIn sheet).
      from1To2: (m, schema) async {
        await m.addColumn(schema.checkIns, schema.checkIns.mood);
      },
      // v3: device-only settings (app language, Username onboarding).
      from2To3: (m, schema) async {
        await m.createTable(schema.settings);
      },
      // v4: sync bookkeeping. Existing rows start unsynced, so everything
      // made before sync existed is pushed on the first sync.
      from3To4: (m, schema) async {
        await m.addColumn(schema.habits, schema.habits.syncedUpdatedAt);
        await m.addColumn(schema.checkIns, schema.checkIns.syncedUpdatedAt);
      },
      // v5: the nightly "How was today?" (device-only).
      from4To5: (m, schema) async {
        await m.createTable(schema.dayEntries);
      },
      // v6: the user's own profile, for the You tab offline.
      from5To6: (m, schema) async {
        await m.createTable(schema.profiles);
      },
      // v7: streak freezes (a check-in marked frozen).
      from6To7: (m, schema) async {
        await m.addColumn(schema.checkIns, schema.checkIns.frozen);
      },
      // v8: past photos imported from the gallery (device-only).
      from7To8: (m, schema) async {
        await m.createTable(schema.importedPhotos);
      },
      // v9: Settings › "Friends can see my grid" (synced profile field).
      from8To9: (m, schema) async {
        await m.addColumn(schema.profiles, schema.profiles.gridPublic);
      },
      // v10: check-in photos shared with friends, waiting to upload.
      from9To10: (m, schema) async {
        await m.createTable(schema.sharedPhotos);
      },
      // v11: shared photos can also go to communities.
      from10To11: (m, schema) async {
        await m.addColumn(
          schema.sharedPhotos,
          schema.sharedPhotos.communityIds,
        );
      },
      // v12: private voice notes on check-ins (device-only).
      from11To12: (m, schema) async {
        await m.addColumn(schema.checkIns, schema.checkIns.voicePath);
        await m.addColumn(schema.checkIns, schema.checkIns.voiceMs);
        await m.addColumn(schema.checkIns, schema.checkIns.voiceLevels);
      },
      // v13: where a check-in was made, and its weather (device-only).
      from12To13: (m, schema) async {
        await m.addColumn(schema.checkIns, schema.checkIns.placeName);
        await m.addColumn(schema.checkIns, schema.checkIns.placeLat);
        await m.addColumn(schema.checkIns, schema.checkIns.placeLng);
        await m.addColumn(schema.checkIns, schema.checkIns.placeAt);
        await m.addColumn(schema.checkIns, schema.checkIns.weatherCode);
        await m.addColumn(schema.checkIns, schema.checkIns.weatherTemp);
      },
      // v14: shared photos to take back off the server.
      from13To14: (m, schema) async {
        await m.createTable(schema.photoRemovals);
      },
    ),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}

@Riverpod(keepAlive: true)
AppDatabase appDatabase(Ref ref) {
  final db = AppDatabase.open();
  ref.onDispose(db.close);
  return db;
}
