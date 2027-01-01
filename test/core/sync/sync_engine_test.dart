import 'dart:io';
import 'dart:typed_data';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/db/tables/habits.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/sync/sync_engine.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import '../db/test_database.dart';
import 'fake_sync_server.dart';

const _user = 'u1';
final _day = LocalDate.ymd(2026, 12, 9);

void main() {
  late FakeSyncServer server;
  late AppDatabase phoneA;
  late AppDatabase phoneB;

  /// Photo files on the phone by relative path.
  late Map<String, Uint8List> files;

  setUp(() {
    files = {};
    server = FakeSyncServer();
    phoneA = openTestDatabase();
    phoneB = openTestDatabase();
  });

  DateTime at(int minute) => DateTime.utc(2026, 12, 9, 7, minute);

  SyncEngine engineFor(AppDatabase db, {int pageSize = 500}) => SyncEngine(
    db: db,
    remote: server,
    userId: _user,
    readPhoto: (path) async => files[path],
    pageSize: pageSize,
    clock: () => at(30),
  );

  Future<SyncOutcome> sync(AppDatabase db) => engineFor(db).sync();

  Future<String> addHabit(
    AppDatabase db, {
    String name = 'Morning run',
    int minute = 0,
  }) => db.habitsDao.createHabit(
    userId: _user,
    name: name,
    icon: 'move',
    color: '#E8472A',
    frequency: HabitFrequency.custom,
    customDays: [1, 3, 5],
    now: at(minute),
  );

  Future<List<HabitRow>> habitsOf(AppDatabase db) => db.select(db.habits).get();

  Future<List<CheckInRow>> checkInsOf(AppDatabase db) =>
      db.select(db.checkIns).get();

  group('push', () {
    test('sends new habits and check-ins, then nothing is pending', () async {
      final id = await addHabit(phoneA);
      await phoneA.checkInsDao.checkIn(
        habitId: id,
        userId: _user,
        date: _day,
        note: 'Ulan pero tuloy.',
        photoPath: 'photos/a.jpg',
        mood: Mood.good,
        now: at(1),
      );

      expect(await phoneA.syncDao.hasPending(_user), isTrue);
      expect(await sync(phoneA), SyncOutcome.synced);

      expect(server.habits[id]!['name'], 'Morning run');
      expect(server.habits[id]!['custom_days'], [1, 3, 5]);
      expect(server.habits[id]!['frequency'], 'custom');
      final row = server.checkIns.values.single;
      expect(row['checked_date'], '2026-12-09');
      expect(await phoneA.syncDao.hasPending(_user), isFalse);
    });

    test('never sends the note, photo or mood', () async {
      final id = await addHabit(phoneA);
      await phoneA.checkInsDao.checkIn(
        habitId: id,
        userId: _user,
        date: _day,
        note: 'Private',
        photoPath: 'photos/a.jpg',
        mood: Mood.great,
        now: at(1),
      );

      await sync(phoneA);

      final sent = server.checkIns.values.single.keys.toSet();
      expect(
        sent,
        containsAll(['id', 'habit_id', 'user_id', 'checked_date']),
      );
      expect(
        sent.intersection({'note', 'photo_path', 'mood'}),
        isEmpty,
      );
    });

    test('a change after syncing is pushed on the next run', () async {
      final id = await addHabit(phoneA);
      await sync(phoneA);

      await phoneA.habitsDao.updateHabit(
        id,
        const HabitsCompanion(name: Value('Evening run')),
        now: at(5),
      );
      expect(await phoneA.syncDao.hasPending(_user), isTrue);
      await sync(phoneA);

      expect(server.habits[id]!['name'], 'Evening run');
      expect(await phoneA.syncDao.hasPending(_user), isFalse);
    });

    test('with nothing pending, nothing is sent', () async {
      await addHabit(phoneA);
      await sync(phoneA);
      final calls = server.upsertCalls;

      await sync(phoneA);

      expect(server.upsertCalls, calls);
    });

    test('a deletion travels as a tombstone', () async {
      final id = await addHabit(phoneA);
      await sync(phoneA);

      await phoneA.habitsDao.deleteHabitAndCheckIns(id, now: at(9));
      await sync(phoneA);

      expect(server.habits[id]!['deleted_at'], isNotNull);
    });
  });

  group('pull', () {
    test(
      'another phone gets the habits and days, not the private parts',
      () async {
        final id = await addHabit(phoneA);
        await phoneA.checkInsDao.checkIn(
          habitId: id,
          userId: _user,
          date: _day,
          note: 'Private',
          mood: Mood.good,
          now: at(1),
        );
        await sync(phoneA);

        expect(await sync(phoneB), SyncOutcome.synced);

        final habit = (await habitsOf(phoneB)).single;
        expect(habit.id, id);
        expect(habit.name, 'Morning run');
        expect(habit.frequency, HabitFrequency.custom);
        expect(habit.customDays, [1, 3, 5]);
        final checkIn = (await checkInsOf(phoneB)).single;
        expect(checkIn.checkedDate, '2026-12-09');
        expect(checkIn.note, isNull);
        expect(checkIn.mood, isNull);
        // Pulled rows are already in sync.
        expect(await phoneB.syncDao.hasPending(_user), isFalse);
      },
    );

    test('an undone day is undone on the other phone too', () async {
      final id = await addHabit(phoneA);
      await phoneA.checkInsDao.checkIn(
        habitId: id,
        userId: _user,
        date: _day,
        now: at(1),
      );
      await sync(phoneA);
      await sync(phoneB);

      await phoneA.checkInsDao.undoCheckIn(habitId: id, date: _day, now: at(2));
      await sync(phoneA);
      await sync(phoneB);

      expect((await checkInsOf(phoneB)).single.deletedAt, isNotNull);
    });

    test('a streak freeze reaches the other phone as frozen', () async {
      final id = await addHabit(phoneA);
      await sync(phoneA);
      await sync(phoneB);

      await phoneA.checkInsDao.freeze(
        habitId: id,
        userId: _user,
        date: _day,
        now: at(1),
      );
      await sync(phoneA);
      expect(server.checkIns.values.single['frozen'], isTrue);
      await sync(phoneB);

      expect((await checkInsOf(phoneB)).single.frozen, isTrue);

      // Checking in that day later makes it a real check-in everywhere.
      await phoneB.checkInsDao.checkIn(
        habitId: id,
        userId: _user,
        date: _day,
        now: at(2),
      );
      await sync(phoneB);
      await sync(phoneA);
      expect((await checkInsOf(phoneA)).single.frozen, isFalse);
    });

    test('reads every page and remembers where it stopped', () async {
      for (var i = 0; i < 5; i++) {
        await addHabit(phoneA, name: 'Habit $i', minute: i);
      }
      await sync(phoneA);

      expect(await engineFor(phoneB, pageSize: 2).sync(), SyncOutcome.synced);

      expect((await habitsOf(phoneB)).length, 5);
      expect(
        await phoneB.syncDao.cursor('sync.cursor.habits.$_user'),
        isNotNull,
      );
    });
  });

  group('conflicts', () {
    test('the newer edit wins on both phones', () async {
      final id = await addHabit(phoneA);
      await sync(phoneA);
      await sync(phoneB);

      // Both edit offline; B's edit is later.
      await phoneA.habitsDao.updateHabit(
        id,
        const HabitsCompanion(name: Value('From A')),
        now: at(10),
      );
      await phoneB.habitsDao.updateHabit(
        id,
        const HabitsCompanion(name: Value('From B')),
        now: at(20),
      );
      await sync(phoneB);
      await sync(phoneA); // A's older edit is dropped by the server…
      await sync(phoneB);

      expect(server.habits[id]!['name'], 'From B');
      expect((await habitsOf(phoneA)).single.name, 'From B'); // …and A updates.
      expect((await habitsOf(phoneB)).single.name, 'From B');
    });

    test('a local edit newer than the server is kept and pushed', () async {
      final id = await addHabit(phoneA);
      await sync(phoneA);
      await sync(phoneB);
      await phoneB.habitsDao.updateHabit(
        id,
        const HabitsCompanion(name: Value('Older on B')),
        now: at(10),
      );
      await sync(phoneB);

      await phoneA.habitsDao.updateHabit(
        id,
        const HabitsCompanion(name: Value('Newer on A')),
        now: at(30),
      );
      await sync(phoneA);

      expect((await habitsOf(phoneA)).single.name, 'Newer on A');
      expect(server.habits[id]!['name'], 'Newer on A');
    });

    test(
      'the same day checked in on two phones becomes one, notes kept',
      () async {
        final id = await addHabit(phoneA);
        await sync(phoneA);
        await sync(phoneB);

        // Both check in today while offline: different ids, same day.
        await phoneA.checkInsDao.checkIn(
          habitId: id,
          userId: _user,
          date: _day,
          note: 'Note on A',
          now: at(10),
        );
        await phoneB.checkInsDao.checkIn(
          habitId: id,
          userId: _user,
          date: _day,
          note: 'Note on B',
          now: at(11),
        );
        await sync(phoneA);
        await sync(phoneB);
        await sync(phoneA);

        expect(server.checkIns, hasLength(1));
        final serverId = server.checkIns.keys.single;
        final onA = (await checkInsOf(phoneA)).single;
        final onB = (await checkInsOf(phoneB)).single;
        expect(onA.id, serverId);
        expect(onB.id, serverId);
        expect(onA.note, 'Note on A');
        expect(onB.note, 'Note on B');
        expect(await phoneB.syncDao.hasPending(_user), isFalse);
      },
    );
  });

  group('failures', () {
    test('offline: reported as offline and everything stays pending', () async {
      await addHabit(phoneA);
      server.failWith = const SocketException('no route');

      expect(await sync(phoneA), SyncOutcome.offline);
      expect(await phoneA.syncDao.hasPending(_user), isTrue);

      server.failWith = null;
      expect(await sync(phoneA), SyncOutcome.synced);
      expect(server.habits, hasLength(1));
    });

    test('other errors are reported as failed', () async {
      await addHabit(phoneA);
      server.failWith = Exception('boom');

      expect(await sync(phoneA), SyncOutcome.failed);
      expect(await phoneA.syncDao.hasPending(_user), isTrue);
    });

    test("a pull brings only the user's own rows, never a friend's", () async {
      // Followers may read a friend's habits (RLS); sync must not copy them.
      server.habits['friend-habit'] = {
        'id': 'friend-habit',
        'user_id': 'friend',
        'name': 'Gym',
        'icon': 'move',
        'color': '#1E8A3E',
        'frequency': 'daily',
        'custom_days': null,
        'is_active': true,
        'created_at': '2026-12-09T07:00:00.000Z',
        'updated_at': '2026-12-09T07:00:00.000Z',
        'deleted_at': null,
        'synced_at': '2026-12-09T07:00:00.000Z',
      };
      server.checkIns['friend-check-in'] = {
        'id': 'friend-check-in',
        'habit_id': 'friend-habit',
        'user_id': 'friend',
        'checked_date': '2026-12-09',
        'frozen': false,
        'created_at': '2026-12-09T07:00:00.000Z',
        'updated_at': '2026-12-09T07:00:00.000Z',
        'deleted_at': null,
        'synced_at': '2026-12-09T07:00:00.000Z',
      };
      await addHabit(phoneA);
      await sync(phoneA);

      await sync(phoneB);

      expect((await habitsOf(phoneB)).map((h) => h.name), ['Morning run']);
      expect(await checkInsOf(phoneB), isEmpty);
    });

    test("only the signed-in user's rows are pushed", () async {
      await addHabit(phoneA);
      await phoneA.habitsDao.createHabit(
        userId: 'someone-else',
        name: 'Not mine',
        icon: 'move',
        color: '#E8472A',
      );

      await sync(phoneA);

      expect(server.habits.values.map((h) => h['name']), ['Morning run']);
    });
  });

  group('profile', () {
    Future<ProfileRow?> profileOf(AppDatabase db) =>
        db.profilesDao.watchProfile(_user).first;

    test(
      'an edit on one phone reaches the server and the other phone',
      () async {
        await phoneA.profilesDao.saveEdit(
          userId: _user,
          displayName: 'Sainty',
          bio: 'Running before shifts.',
          squareLight: SquareLight.violet,
          now: at(0),
        );

        await sync(phoneA);
        expect(server.profiles[_user], containsPair('display_name', 'Sainty'));
        expect(server.profiles[_user], containsPair('square_light', 'violet'));
        expect((await profileOf(phoneA))!.pendingPush, isFalse);

        await sync(phoneB);
        final b = (await profileOf(phoneB))!;
        expect(b.displayName, 'Sainty');
        expect(b.bio, 'Running before shifts.');
        expect(b.squareLight, SquareLight.violet);
      },
    );

    test("a pull never overwrites an edit that hasn't gone up", () async {
      server.profiles[_user] = {
        'display_name': 'Old',
        'bio': null,
        'square_light': 'amber',
        'updated_at': '2026-12-09T07:00:00.000Z',
      };
      await phoneA.profilesDao.saveEdit(
        userId: _user,
        displayName: 'New',
        bio: null,
        squareLight: SquareLight.coral,
        now: at(5),
      );
      server.failWith = null;

      // Offline push: the pull (also offline) can't run either; then online.
      await phoneA.profilesDao.applyRemote(
        userId: _user,
        displayName: 'Old',
        bio: null,
        squareLight: SquareLight.amber,
        updatedAt: at(0),
      );
      expect((await profileOf(phoneA))!.displayName, 'New');

      await sync(phoneA);
      expect(server.profiles[_user], containsPair('display_name', 'New'));
      expect((await profileOf(phoneA))!.displayName, 'New');
    });

    test('"Friends can see my grid" travels with the profile', () async {
      await phoneA.profilesDao.saveEdit(
        userId: _user,
        displayName: 'Sainty',
        bio: null,
        squareLight: SquareLight.amber,
        now: at(0),
      );
      await sync(phoneA);
      expect(server.profiles[_user], containsPair('grid_public', true));

      await phoneA.profilesDao.setGridPublic(
        userId: _user,
        gridPublic: false,
        now: at(1),
      );
      await sync(phoneA);
      expect(server.profiles[_user], containsPair('grid_public', false));
      expect(server.profiles[_user], containsPair('display_name', 'Sainty'));

      await sync(phoneB);
      expect((await profileOf(phoneB))!.gridPublic, isFalse);
    });

    test('an unknown square light reads as amber', () {
      expect(squareLightFromRemote('plaid'), SquareLight.amber);
      expect(squareLightFromRemote(null), SquareLight.amber);
      expect(squareLightFromRemote('blue'), SquareLight.blue);
    });
  });

  test('counts the check-ins waiting to sync', () async {
    final habit = await addHabit(phoneA);
    final counts = <int>[];
    final sub = phoneA.syncDao
        .watchPendingCheckInCount(_user)
        .listen(counts.add);
    await phoneA.checkInsDao.checkIn(
      habitId: habit,
      userId: _user,
      date: _day,
      now: at(1),
    );
    await phoneA.checkInsDao.checkIn(
      habitId: habit,
      userId: _user,
      date: _day.addDays(-1),
      now: at(2),
    );
    await pumpEventQueue();
    expect(counts.last, 2);

    await sync(phoneA);
    await pumpEventQueue();
    expect(counts.last, 0);
    await sub.cancel();
  });

  group('shared photos', () {
    final bytes = Uint8List.fromList([1, 2, 3]);

    Future<String> checkInWithPhoto(
      AppDatabase db,
      String habitId, {
      String photo = 'photos/a.jpg',
      int minute = 1,
      List<String> communityIds = const [],
    }) async {
      files[photo] = bytes;
      await db.checkInsDao.checkIn(
        habitId: habitId,
        userId: _user,
        date: _day,
        note: 'Private',
        photoPath: photo,
        now: at(minute),
      );
      return db.sharedPhotosDao.share(
        userId: _user,
        habitId: habitId,
        date: _day,
        photoPath: photo,
        communityIds: communityIds,
        now: at(minute),
      );
    }

    test('uploads the photo and posts it after its check-in', () async {
      final habit = await addHabit(phoneA);
      final id = await checkInWithPhoto(phoneA, habit);

      expect(await sync(phoneA), SyncOutcome.synced);

      final path = '$_user/${habit}_2026-12-09.jpg';
      expect(server.uploads[path], bytes);
      expect(server.posts[id], containsPair('photo_path', path));
      expect(server.posts[id], containsPair('habit_id', habit));
      expect(server.posts[id], containsPair('checked_date', '2026-12-09'));
      // Still nothing private on the check-in itself.
      expect(server.checkIns.values.single.keys, isNot(contains('note')));
      expect(await phoneA.sharedPhotosDao.pending(_user), isEmpty);
      final row = await phoneA.select(phoneA.sharedPhotos).getSingle();
      expect(row.uploadedAt, at(30));
    });

    test('sends the post to the chosen communities too', () async {
      final habit = await addHabit(phoneA);
      final id = await checkInWithPhoto(
        phoneA,
        habit,
        communityIds: ['gym', 'lakad'],
      );

      expect(await sync(phoneA), SyncOutcome.synced);

      expect(server.posts, contains(id));
      expect(server.communityPosts[id], {'gym', 'lakad'});
      expect(await phoneA.sharedPhotosDao.pending(_user), isEmpty);
    });

    test('followers only: no community shares', () async {
      final habit = await addHabit(phoneA);
      await checkInWithPhoto(phoneA, habit);

      expect(await sync(phoneA), SyncOutcome.synced);

      expect(server.posts, hasLength(1));
      expect(server.communityPosts, isEmpty);
    });

    test('waits while its check-in is not on the server yet', () async {
      final habit = await addHabit(phoneA);
      await checkInWithPhoto(phoneA, habit);
      // An edit lands while the check-in is being pushed: still pending.
      server.duringCheckInPush = () async {
        server.duringCheckInPush = null;
        await phoneA.checkInsDao.checkIn(
          habitId: habit,
          userId: _user,
          date: _day,
          note: 'Edited',
          photoPath: 'photos/a.jpg',
          now: at(9),
        );
      };

      expect(await sync(phoneA), SyncOutcome.synced);
      expect(server.uploads, isEmpty);
      expect(server.posts, isEmpty);
      expect(await phoneA.sharedPhotosDao.pending(_user), hasLength(1));

      expect(await sync(phoneA), SyncOutcome.synced);
      expect(server.posts, hasLength(1));
      expect(await phoneA.sharedPhotosDao.pending(_user), isEmpty);
    });

    test('drops the share when its check-in was undone', () async {
      final habit = await addHabit(phoneA);
      await checkInWithPhoto(phoneA, habit);
      await phoneA.checkInsDao.undoCheckIn(
        habitId: habit,
        date: _day,
        now: at(5),
      );

      expect(await sync(phoneA), SyncOutcome.synced);

      expect(server.uploads, isEmpty);
      expect(server.posts, isEmpty);
      expect(await phoneA.select(phoneA.sharedPhotos).get(), isEmpty);
    });

    test('drops the share when its check-in is missing', () async {
      final habit = await addHabit(phoneA);
      await phoneA.sharedPhotosDao.share(
        userId: _user,
        habitId: habit,
        date: _day,
        photoPath: 'photos/a.jpg',
      );
      files['photos/a.jpg'] = bytes;

      expect(await sync(phoneA), SyncOutcome.synced);

      expect(server.posts, isEmpty);
      expect(await phoneA.select(phoneA.sharedPhotos).get(), isEmpty);
    });

    test('drops the share when the photo file is gone', () async {
      final habit = await addHabit(phoneA);
      await checkInWithPhoto(phoneA, habit);
      files.clear();

      expect(await sync(phoneA), SyncOutcome.synced);

      expect(server.uploads, isEmpty);
      expect(server.posts, isEmpty);
      expect(await phoneA.select(phoneA.sharedPhotos).get(), isEmpty);
    });

    test('one failing photo stays queued; the others go up', () async {
      final run = await addHabit(phoneA);
      final read = await addHabit(phoneA, name: 'Read', minute: 1);
      await checkInWithPhoto(phoneA, run);
      final readShare = await checkInWithPhoto(
        phoneA,
        read,
        photo: 'photos/b.jpg',
        minute: 2,
      );
      final failing = '$_user/${run}_2026-12-09.jpg';
      server.failUpload = (path) => path == failing ? Exception('boom') : null;

      expect(await sync(phoneA), SyncOutcome.synced);
      expect(server.posts.keys, [readShare]);
      expect(await phoneA.sharedPhotosDao.pending(_user), hasLength(1));

      server.failUpload = null;
      expect(await sync(phoneA), SyncOutcome.synced);
      expect(server.posts, hasLength(2));
      expect(server.uploads.keys, contains(failing));
      expect(await phoneA.sharedPhotosDao.pending(_user), isEmpty);
    });

    test('offline: reported as offline and the share stays queued', () async {
      final habit = await addHabit(phoneA);
      await checkInWithPhoto(phoneA, habit);
      server.failUpload = (_) => const SocketException('no route');

      expect(await sync(phoneA), SyncOutcome.offline);
      expect(await phoneA.sharedPhotosDao.pending(_user), hasLength(1));

      server.failUpload = null;
      expect(await sync(phoneA), SyncOutcome.synced);
      expect(server.posts, hasLength(1));
    });

    test('sharing the day again replaces the photo, one post', () async {
      final habit = await addHabit(phoneA);
      final id = await checkInWithPhoto(phoneA, habit);
      await sync(phoneA);

      final newer = Uint8List.fromList([9, 9]);
      files['photos/b.jpg'] = newer;
      await phoneA.checkInsDao.checkIn(
        habitId: habit,
        userId: _user,
        date: _day,
        photoPath: 'photos/b.jpg',
        now: at(10),
      );
      expect(
        await phoneA.sharedPhotosDao.share(
          userId: _user,
          habitId: habit,
          date: _day,
          photoPath: 'photos/b.jpg',
        ),
        id,
      );
      await sync(phoneA);

      expect(server.posts.keys, [id]);
      expect(server.uploads.values.single, newer);
      expect(await phoneA.sharedPhotosDao.pending(_user), isEmpty);
    });

    group('taken back', () {
      final path = RegExp('.*_2026-12-09.jpg');

      test('the post and the photo leave the server', () async {
        final habit = await addHabit(phoneA);
        await checkInWithPhoto(phoneA, habit);
        await sync(phoneA);
        expect(server.uploads.keys.single, matches(path));

        expect(
          await phoneA.sharedPhotosDao.stopSharing(
            userId: _user,
            habitId: habit,
            date: _day,
          ),
          isTrue,
        );
        expect(await sync(phoneA), SyncOutcome.synced);

        expect(server.posts, isEmpty);
        expect(server.uploads, isEmpty);
        // The check-in and its private photo stay.
        expect(server.checkIns.values.single['deleted_at'], isNull);
        final row = await phoneA.select(phoneA.checkIns).getSingle();
        expect(row.photoPath, 'photos/a.jpg');
        expect(row.deletedAt, isNull);

        // Once is enough.
        await sync(phoneA);
        expect(server.removals, hasLength(1));
      });

      test('offline: kept for the next run', () async {
        final habit = await addHabit(phoneA);
        await checkInWithPhoto(phoneA, habit);
        await sync(phoneA);
        await phoneA.sharedPhotosDao.stopSharing(
          userId: _user,
          habitId: habit,
          date: _day,
        );
        server.failWith = const SocketException('x');
        expect(
          await engineFor(phoneA).removeSharedPhotos(),
          SyncOutcome.offline,
        );
        expect(await phoneA.sharedPhotosDao.hasPending(_user), isTrue);

        server.failWith = null;
        expect(
          await engineFor(phoneA).removeSharedPhotos(),
          SyncOutcome.synced,
        );
        expect(server.uploads, isEmpty);
        expect(await phoneA.sharedPhotosDao.hasPending(_user), isFalse);
      });

      test('a refused removal is retried and holds nothing else up', () async {
        final habit = await addHabit(phoneA);
        await checkInWithPhoto(phoneA, habit);
        await sync(phoneA);
        await phoneA.sharedPhotosDao.stopSharing(
          userId: _user,
          habitId: habit,
          date: _day,
        );
        await addHabit(phoneA, name: 'Read', minute: 2);
        server.removeFailWith = Exception('boom');

        expect(await sync(phoneA), SyncOutcome.failed);
        expect(server.habits, hasLength(2));
        expect(server.uploads, hasLength(1));

        server.removeFailWith = null;
        expect(await sync(phoneA), SyncOutcome.synced);
        expect(server.uploads, isEmpty);
      });

      test('a waiting photo never goes up', () async {
        final habit = await addHabit(phoneA);
        await checkInWithPhoto(phoneA, habit);
        expect(
          await phoneA.sharedPhotosDao.stopSharing(
            userId: _user,
            habitId: habit,
            date: _day,
          ),
          isFalse,
        );

        await sync(phoneA);

        expect(server.uploadCalls, 0);
        expect(server.posts, isEmpty);
      });

      test('undone and checked in again: the old photo stays gone', () async {
        final habit = await addHabit(phoneA);
        await checkInWithPhoto(phoneA, habit);
        await sync(phoneA);
        await phoneA.checkInsDao.undoCheckIn(
          habitId: habit,
          date: _day,
          now: at(5),
        );
        // Before any sync: the server never hears of the undo.
        await phoneA.checkInsDao.checkIn(
          habitId: habit,
          userId: _user,
          date: _day,
          now: at(6),
        );

        expect(await sync(phoneA), SyncOutcome.synced);

        expect(server.checkIns.values.single['deleted_at'], isNull);
        expect(server.posts, isEmpty);
        expect(server.uploads, isEmpty);
      });

      test('undone on a phone that did not share it', () async {
        final habit = await addHabit(phoneA);
        await checkInWithPhoto(phoneA, habit);
        await sync(phoneA);
        await sync(phoneB);
        await phoneB.checkInsDao.undoCheckIn(
          habitId: habit,
          date: _day,
          now: at(5),
        );

        await sync(phoneB);

        expect(server.posts, isEmpty);
        expect(server.uploads, isEmpty);
      });

      test('shared again: a new post with the new photo', () async {
        final habit = await addHabit(phoneA);
        final first = await checkInWithPhoto(phoneA, habit);
        await sync(phoneA);
        await phoneA.sharedPhotosDao.stopSharing(
          userId: _user,
          habitId: habit,
          date: _day,
        );
        final second = await checkInWithPhoto(
          phoneA,
          habit,
          photo: 'photos/b.jpg',
          minute: 7,
        );
        expect(second, isNot(first));

        // Even uploaded on its own, the old one goes first.
        expect(
          await engineFor(phoneA).uploadSharedPhoto(second),
          PhotoUpload.uploaded,
        );

        expect(server.posts.keys, [second]);
        expect(server.uploads, hasLength(1));
        await sync(phoneA);
        expect(server.posts.keys, [second]);
        expect(server.uploads, hasLength(1));
      });

      test('a deleted habit takes all its photos along', () async {
        final habit = await addHabit(phoneA);
        final other = await addHabit(phoneA, name: 'Read', minute: 1);
        await checkInWithPhoto(phoneA, habit);
        await checkInWithPhoto(phoneA, other, photo: 'photos/b.jpg');
        await sync(phoneA);

        await phoneA.habitsDao.deleteHabitAndCheckIns(habit, now: at(9));
        expect(await sync(phoneA), SyncOutcome.synced);

        expect(server.removals, [(habit, null)]);
        expect(server.posts.values.single['habit_id'], other);
        expect(server.uploads.keys.single, contains(other));
      });
    });

    group('low-data mode (Wi-Fi gate)', () {
      var gateOpen = true;
      setUp(() => gateOpen = true);

      SyncEngine gated(AppDatabase db, {Duration? timeout}) => SyncEngine(
        db: db,
        remote: server,
        userId: _user,
        readPhoto: (path) async => files[path],
        mayUploadPhotos: () async => gateOpen,
        photoUploadTimeout: timeout ?? const Duration(seconds: 45),
        clock: () => at(30),
      );

      test(
        'shut: sync skips the photo, keeps it queued, syncs the rest',
        () async {
          gateOpen = false;
          final habit = await addHabit(phoneA);
          await checkInWithPhoto(phoneA, habit);

          expect(await gated(phoneA).sync(), SyncOutcome.synced);

          expect(server.checkIns, hasLength(1));
          expect(server.uploadCalls, 0);
          expect(server.posts, isEmpty);
          expect(await phoneA.sharedPhotosDao.pending(_user), hasLength(1));
        },
      );

      test('open (Wi-Fi, or low-data mode off): sync uploads', () async {
        final habit = await addHabit(phoneA);
        await checkInWithPhoto(phoneA, habit);
        gateOpen = false;
        await gated(phoneA).sync();

        gateOpen = true;
        expect(await gated(phoneA).sync(), SyncOutcome.synced);

        expect(server.posts, hasLength(1));
        expect(await phoneA.sharedPhotosDao.pending(_user), isEmpty);
      });

      test('one photo: waits for Wi-Fi unless forced', () async {
        gateOpen = false;
        final habit = await addHabit(phoneA);
        final id = await checkInWithPhoto(phoneA, habit);

        expect(
          await gated(phoneA).uploadSharedPhoto(id),
          PhotoUpload.waitingForWifi,
        );
        expect(server.uploadCalls, 0);

        expect(
          await gated(phoneA).uploadSharedPhoto(id, force: true),
          PhotoUpload.uploaded,
        );
        // The check-in went up first, then the photo and its post.
        expect(server.checkIns, hasLength(1));
        expect(server.posts[id], isNotNull);
        expect(await phoneA.sharedPhotosDao.pending(_user), isEmpty);
        // Already done.
        expect(
          await gated(phoneA).uploadSharedPhoto(id),
          PhotoUpload.uploaded,
        );
      });

      test('one photo: tells timeouts, no connection and server errors '
          'apart, and keeps it queued', () async {
        final habit = await addHabit(phoneA);
        final id = await checkInWithPhoto(phoneA, habit);

        server.uploadDelay = const Duration(milliseconds: 50);
        expect(
          await gated(
            phoneA,
            timeout: const Duration(milliseconds: 5),
          ).uploadSharedPhoto(id),
          PhotoUpload.timedOut,
        );
        server
          ..uploadDelay = null
          ..failUpload = (_) => const SocketException('no route');
        expect(await gated(phoneA).uploadSharedPhoto(id), PhotoUpload.offline);

        server.failUpload = (_) => Exception('500');
        expect(await gated(phoneA).uploadSharedPhoto(id), PhotoUpload.failed);

        expect(await phoneA.sharedPhotosDao.pending(_user), hasLength(1));
      });

      test('one photo: gone when its check-in was undone', () async {
        final habit = await addHabit(phoneA);
        final id = await checkInWithPhoto(phoneA, habit);
        await phoneA.checkInsDao.undoCheckIn(
          habitId: habit,
          date: _day,
          now: at(5),
        );

        expect(await gated(phoneA).uploadSharedPhoto(id), PhotoUpload.gone);
        expect(await gated(phoneA).uploadSharedPhoto('nope'), PhotoUpload.gone);
      });
    });
  });
}
