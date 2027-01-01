// dart format width=80
import 'package:bakas/core/db/app_database.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v10.dart' as v10;
import 'generated/schema_v11.dart' as v11;
import 'generated/schema_v12.dart' as v12;
import 'generated/schema_v13.dart' as v13;
import 'generated/schema_v14.dart' as v14;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;
import 'generated/schema_v4.dart' as v4;
import 'generated/schema_v5.dart' as v5;
import 'generated/schema_v6.dart' as v6;
import 'generated/schema_v7.dart' as v7;
import 'generated/schema_v8.dart' as v8;
import 'generated/schema_v9.dart' as v9;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  group('simple database migrations', () {
    // These simple tests verify all possible schema updates with a simple (no
    // data) migration. This is a quick way to ensure that written database
    // migrations properly alter the schema.
    const versions = GeneratedHelper.versions;
    for (final (i, fromVersion) in versions.indexed) {
      group('from $fromVersion', () {
        for (final toVersion in versions.skip(i + 1)) {
          test('to $toVersion', () async {
            final schema = await verifier.schemaAt(fromVersion);
            final db = AppDatabase(schema.newConnection());
            await verifier.migrateAndValidate(db, toVersion);
            await db.close();
          });
        }
      });
    }
  });

  // v1 → v2 adds `check_ins.mood`: existing habits and check-ins (with
  // their private notes) must survive untouched, with no mood.
  test('migration from v1 to v2 does not corrupt data', () async {
    const at = '2026-12-06T07:00:00.000Z';
    const oldHabit = v1.HabitsData(
      id: 'h1',
      createdAt: at,
      updatedAt: at,
      userId: 'u1',
      name: 'Morning run',
      icon: 'run',
      color: '#E8472A',
      frequency: 'daily',
      isActive: 1,
    );
    final oldHabitsData = <v1.HabitsData>[oldHabit];
    final expectedNewHabitsData = <v2.HabitsData>[
      v2.HabitsData(
        id: oldHabit.id,
        createdAt: at,
        updatedAt: at,
        userId: oldHabit.userId,
        name: oldHabit.name,
        icon: oldHabit.icon,
        color: oldHabit.color,
        frequency: oldHabit.frequency,
        isActive: 1,
      ),
    ];

    final oldCheckInsData = <v1.CheckInsData>[
      const v1.CheckInsData(
        id: 'c1',
        createdAt: at,
        updatedAt: at,
        habitId: 'h1',
        userId: 'u1',
        checkedDate: '2026-12-06',
        note: 'Ulan pero tuloy.',
      ),
    ];
    final expectedNewCheckInsData = <v2.CheckInsData>[
      const v2.CheckInsData(
        id: 'c1',
        createdAt: at,
        updatedAt: at,
        habitId: 'h1',
        userId: 'u1',
        checkedDate: '2026-12-06',
        note: 'Ulan pero tuloy.',
      ),
    ];

    await verifier.testWithDataIntegrity(
      oldVersion: 1,
      newVersion: 2,
      createOld: v1.DatabaseAtV1.new,
      createNew: v2.DatabaseAtV2.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insertAll(oldDb.habits, oldHabitsData)
          ..insertAll(oldDb.checkIns, oldCheckInsData);
      },
      validateItems: (newDb) async {
        expect(expectedNewHabitsData, await newDb.select(newDb.habits).get());
        expect(
          expectedNewCheckInsData,
          await newDb.select(newDb.checkIns).get(),
        );
      },
    );
  });

  // v2 → v3 adds the device-only `settings` table: habits and check-ins
  // stay as they were, and the new table starts empty.
  test('migration from v2 to v3 keeps data and adds settings', () async {
    const at = '2026-12-06T07:00:00.000Z';
    const habit = v2.HabitsData(
      id: 'h1',
      createdAt: at,
      updatedAt: at,
      userId: 'u1',
      name: 'Morning run',
      icon: 'run',
      color: '#E8472A',
      frequency: 'daily',
      isActive: 1,
    );
    const checkIn = v2.CheckInsData(
      id: 'c1',
      createdAt: at,
      updatedAt: at,
      habitId: 'h1',
      userId: 'u1',
      checkedDate: '2026-12-06',
      note: 'Ulan pero tuloy.',
      mood: 3,
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 2,
      newVersion: 3,
      createOld: v2.DatabaseAtV2.new,
      createNew: v3.DatabaseAtV3.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insertAll(oldDb.habits, [habit])
          ..insertAll(oldDb.checkIns, [checkIn]);
      },
      validateItems: (newDb) async {
        expect(
          (await newDb.select(newDb.habits).get()).single.name,
          'Morning run',
        );
        final row = (await newDb.select(newDb.checkIns).get()).single;
        expect(row.note, 'Ulan pero tuloy.');
        expect(row.mood, 3);
        expect(await newDb.select(newDb.settings).get(), isEmpty);
      },
    );
  });

  // v3 → v4 adds `synced_updated_at` (sync bookkeeping): data stays, and
  // every existing row starts unsynced so the first sync pushes it.
  test('migration from v3 to v4 keeps data, all rows unsynced', () async {
    const at = '2026-12-06T07:00:00.000Z';
    const habit = v3.HabitsData(
      id: 'h1',
      createdAt: at,
      updatedAt: at,
      userId: 'u1',
      name: 'Morning run',
      icon: 'run',
      color: '#E8472A',
      frequency: 'daily',
      isActive: 1,
    );
    const checkIn = v3.CheckInsData(
      id: 'c1',
      createdAt: at,
      updatedAt: at,
      habitId: 'h1',
      userId: 'u1',
      checkedDate: '2026-12-06',
      note: 'Ulan pero tuloy.',
      mood: 3,
    );
    const setting = v3.SettingsData(key: 'language', value: 'fil');

    await verifier.testWithDataIntegrity(
      oldVersion: 3,
      newVersion: 4,
      createOld: v3.DatabaseAtV3.new,
      createNew: v4.DatabaseAtV4.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insertAll(oldDb.habits, [habit])
          ..insertAll(oldDb.checkIns, [checkIn])
          ..insertAll(oldDb.settings, [setting]);
      },
      validateItems: (newDb) async {
        final h = (await newDb.select(newDb.habits).get()).single;
        expect(h.name, 'Morning run');
        expect(h.syncedUpdatedAt, isNull);
        final c = (await newDb.select(newDb.checkIns).get()).single;
        expect(c.note, 'Ulan pero tuloy.');
        expect(c.mood, 3);
        expect(c.syncedUpdatedAt, isNull);
        expect((await newDb.select(newDb.settings).get()).single.value, 'fil');
      },
    );
  });

  // v4 → v5 adds `day_entries` (the nightly "How was today?"): everything
  // else stays, and the new table starts empty.
  test(
    'migration from v4 to v5 keeps data, adds an empty day_entries',
    () async {
      const at = '2026-12-06T07:00:00.000Z';
      const habit = v4.HabitsData(
        id: 'h1',
        createdAt: at,
        updatedAt: at,
        userId: 'u1',
        name: 'Morning run',
        icon: 'run',
        color: '#E8472A',
        frequency: 'daily',
        isActive: 1,
      );
      const checkIn = v4.CheckInsData(
        id: 'c1',
        createdAt: at,
        updatedAt: at,
        habitId: 'h1',
        userId: 'u1',
        checkedDate: '2026-12-06',
        note: 'Ulan pero tuloy.',
        mood: 3,
      );

      await verifier.testWithDataIntegrity(
        oldVersion: 4,
        newVersion: 5,
        createOld: v4.DatabaseAtV4.new,
        createNew: v5.DatabaseAtV5.new,
        openTestedDatabase: AppDatabase.new,
        createItems: (batch, oldDb) {
          batch
            ..insertAll(oldDb.habits, [habit])
            ..insertAll(oldDb.checkIns, [checkIn]);
        },
        validateItems: (newDb) async {
          expect(
            (await newDb.select(newDb.habits).get()).single.name,
            'Morning run',
          );
          expect(
            (await newDb.select(newDb.checkIns).get()).single.note,
            'Ulan pero tuloy.',
          );
          expect(await newDb.select(newDb.dayEntries).get(), isEmpty);
        },
      );
    },
  );

  // v5 → v6 adds `profiles` (the user's own profile, offline): everything
  // else stays, and the new table starts empty.
  test('migration from v5 to v6 keeps data, adds an empty profiles', () async {
    const entry = v5.DayEntriesData(
      userId: 'u1',
      date: '2026-12-06',
      mood: 3,
      line: 'Long shift.',
      createdAt: '2026-12-06T14:00:00.000Z',
      updatedAt: '2026-12-06T14:00:00.000Z',
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 5,
      newVersion: 6,
      createOld: v5.DatabaseAtV5.new,
      createNew: v6.DatabaseAtV6.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) => batch.insertAll(oldDb.dayEntries, [entry]),
      validateItems: (newDb) async {
        expect(
          (await newDb.select(newDb.dayEntries).get()).single.line,
          'Long shift.',
        );
        expect(await newDb.select(newDb.profiles).get(), isEmpty);
      },
    );
  });

  // v6 → v7 adds `check_ins.frozen` (streak freezes): existing check-ins
  // are real ones, and stay synced (the server's column defaults to false).
  test('migration from v6 to v7 keeps check-ins, none frozen', () async {
    const at = '2026-12-06T07:00:00.000Z';
    const habit = v6.HabitsData(
      id: 'h1',
      createdAt: at,
      updatedAt: at,
      userId: 'u1',
      name: 'Morning run',
      icon: 'run',
      color: '#E8472A',
      frequency: 'daily',
      isActive: 1,
    );
    const checkIn = v6.CheckInsData(
      id: 'c1',
      createdAt: at,
      updatedAt: at,
      syncedUpdatedAt: at,
      habitId: 'h1',
      userId: 'u1',
      checkedDate: '2026-12-06',
      note: 'Ulan pero tuloy.',
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 6,
      newVersion: 7,
      createOld: v6.DatabaseAtV6.new,
      createNew: v7.DatabaseAtV7.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insertAll(oldDb.habits, [habit])
          ..insertAll(oldDb.checkIns, [checkIn]);
      },
      validateItems: (newDb) async {
        final c = (await newDb.select(newDb.checkIns).get()).single;
        expect(c.note, 'Ulan pero tuloy.');
        expect(c.frozen, 0);
        expect(c.syncedUpdatedAt, c.updatedAt);
      },
    );
  });

  // v7 → v8 adds `imported_photos` (gallery import, device-only): check-ins
  // stay as they were, and there's nothing imported yet.
  test('migration from v7 to v8 keeps check-ins, imports none', () async {
    const at = '2026-12-06T07:00:00.000Z';
    const habit = v7.HabitsData(
      id: 'h1',
      createdAt: at,
      updatedAt: at,
      userId: 'u1',
      name: 'Morning run',
      icon: 'run',
      color: '#E8472A',
      frequency: 'daily',
      isActive: 1,
    );
    const checkIn = v7.CheckInsData(
      id: 'c1',
      createdAt: at,
      updatedAt: at,
      habitId: 'h1',
      userId: 'u1',
      checkedDate: '2026-12-06',
      photoPath: 'photos/a.jpg',
      frozen: 0,
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 7,
      newVersion: 8,
      createOld: v7.DatabaseAtV7.new,
      createNew: v8.DatabaseAtV8.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insertAll(oldDb.habits, [habit])
          ..insertAll(oldDb.checkIns, [checkIn]);
      },
      validateItems: (newDb) async {
        final c = (await newDb.select(newDb.checkIns).get()).single;
        expect(c.photoPath, 'photos/a.jpg');
        expect(await newDb.select(newDb.importedPhotos).get(), isEmpty);
      },
    );
  });

  // v8 → v9 adds `profiles.grid_public` ("Friends can see my grid"): an
  // existing profile starts shared, the default, and keeps its fields.
  test('migration from v8 to v9 keeps the profile, grid shared', () async {
    const profile = v8.ProfilesData(
      userId: 'u1',
      displayName: 'Sainty',
      bio: 'Running before shifts.',
      squareLight: 'green',
      pendingPush: 0,
      updatedAt: '2026-12-06T07:00:00.000Z',
    );

    await verifier.testWithDataIntegrity(
      oldVersion: 8,
      newVersion: 9,
      createOld: v8.DatabaseAtV8.new,
      createNew: v9.DatabaseAtV9.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insertAll(oldDb.profiles, [profile]);
      },
      validateItems: (newDb) async {
        final p = (await newDb.select(newDb.profiles).get()).single;
        expect(p.displayName, 'Sainty');
        expect(p.squareLight, 'green');
        expect(p.gridPublic, 1);
      },
    );
  });

  // v10 → v11 adds `shared_photos.community_ids`: a photo already waiting
  // keeps its place in the outbox and goes to followers only.
  test(
    'migration from v10 to v11 keeps queued photos, no communities',
    () async {
      const queued = v10.SharedPhotosData(
        id: 's1',
        userId: 'u1',
        habitId: 'h1',
        date: '2026-12-18',
        photoPath: 'photos/a.jpg',
        createdAt: '2026-12-18T07:00:00.000Z',
      );

      await verifier.testWithDataIntegrity(
        oldVersion: 10,
        newVersion: 11,
        createOld: v10.DatabaseAtV10.new,
        createNew: v11.DatabaseAtV11.new,
        openTestedDatabase: AppDatabase.new,
        createItems: (batch, oldDb) {
          batch.insertAll(oldDb.sharedPhotos, [queued]);
        },
        validateItems: (newDb) async {
          final s = (await newDb.select(newDb.sharedPhotos).get()).single;
          expect(s.photoPath, 'photos/a.jpg');
          expect(s.uploadedAt, isNull);
          expect(s.communityIds, '');
        },
      );
    },
  );

  // v11 → v12 adds the voice note columns: check-ins keep their private
  // note and photo, with no voice note.
  test('migration from v11 to v12 keeps check-ins, no voice note', () async {
    const at = '2026-12-18T07:00:00.000Z';
    await verifier.testWithDataIntegrity(
      oldVersion: 11,
      newVersion: 12,
      createOld: v11.DatabaseAtV11.new,
      createNew: v12.DatabaseAtV12.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insert(
            oldDb.habits,
            const v11.HabitsData(
              id: 'h1',
              userId: 'u1',
              name: 'Read',
              icon: 'book',
              color: '#2AA8E8',
              frequency: 'daily',
              isActive: 1,
              createdAt: at,
              updatedAt: at,
            ),
          )
          ..insert(
            oldDb.checkIns,
            const v11.CheckInsData(
              id: 'c1',
              habitId: 'h1',
              userId: 'u1',
              checkedDate: '2026-12-18',
              note: 'Ulan pero tuloy.',
              photoPath: 'photos/a.jpg',
              frozen: 0,
              createdAt: at,
              updatedAt: at,
            ),
          );
      },
      validateItems: (newDb) async {
        final c = (await newDb.select(newDb.checkIns).get()).single;
        expect(c.note, 'Ulan pero tuloy.');
        expect(c.photoPath, 'photos/a.jpg');
        expect(c.voicePath, isNull);
        expect(c.voiceMs, isNull);
        expect(c.voiceLevels, isNull);
      },
    );
  });

  // v13 → v13 adds the place and weather columns: check-ins keep their
  // private note and photo, with no place.
  test('migration from v12 to v13 keeps check-ins, no place', () async {
    const at = '2026-12-18T07:00:00.000Z';
    await verifier.testWithDataIntegrity(
      oldVersion: 12,
      newVersion: 13,
      createOld: v12.DatabaseAtV12.new,
      createNew: v13.DatabaseAtV13.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch
          ..insert(
            oldDb.habits,
            const v12.HabitsData(
              id: 'h1',
              userId: 'u1',
              name: 'Read',
              icon: 'book',
              color: '#2AA8E8',
              frequency: 'daily',
              isActive: 1,
              createdAt: at,
              updatedAt: at,
            ),
          )
          ..insert(
            oldDb.checkIns,
            const v12.CheckInsData(
              id: 'c1',
              habitId: 'h1',
              userId: 'u1',
              checkedDate: '2026-12-18',
              note: 'Ulan pero tuloy.',
              photoPath: 'photos/a.jpg',
              frozen: 0,
              createdAt: at,
              updatedAt: at,
            ),
          );
      },
      validateItems: (newDb) async {
        final c = (await newDb.select(newDb.checkIns).get()).single;
        expect(c.note, 'Ulan pero tuloy.');
        expect(c.photoPath, 'photos/a.jpg');
        expect(c.placeName, isNull);
        expect(c.placeAt, isNull);
        expect(c.weatherCode, isNull);
      },
    );
  });

  // v13 → v14 adds the removal outbox: what was shared stays shared.
  test('migration from v13 to v14 keeps shared photos', () async {
    await verifier.testWithDataIntegrity(
      oldVersion: 13,
      newVersion: 14,
      createOld: v13.DatabaseAtV13.new,
      createNew: v14.DatabaseAtV14.new,
      openTestedDatabase: AppDatabase.new,
      createItems: (batch, oldDb) {
        batch.insert(
          oldDb.sharedPhotos,
          const v13.SharedPhotosData(
            id: 's1',
            userId: 'u1',
            habitId: 'h1',
            date: '2026-12-18',
            photoPath: 'photos/a.jpg',
            createdAt: '2026-12-18T07:00:00.000Z',
            communityIds: '',
            uploadedAt: '2026-12-18T07:01:00.000Z',
          ),
        );
      },
      validateItems: (newDb) async {
        final s = (await newDb.select(newDb.sharedPhotos).get()).single;
        expect(s.uploadedAt, '2026-12-18T07:01:00.000Z');
        expect(await newDb.select(newDb.photoRemovals).get(), isEmpty);
      },
    );
  });
}
