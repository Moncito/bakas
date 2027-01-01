import 'dart:io';
import 'dart:typed_data';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/sync/sync_controller.dart';
import 'package:bakas/core/sync/sync_engine.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:bakas/features/community/data/friends_providers.dart';
import 'package:bakas/features/community/data/friends_repository.dart';
import 'package:bakas/features/community/data/stop_sharing.dart';
import 'package:bakas/features/community/domain/feed.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../core/sync/fake_sync_server.dart';
import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/fake_friends_repository.dart';

final _day = LocalDate.ymd(2026, 12, 9);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late FakeSyncServer server;
  late SyncController sync;
  late FakeFriendsRepository friends;
  late ProviderContainer container;
  late String habit;

  setUp(() async {
    db = openTestDatabase();
    server = FakeSyncServer();
    friends = FakeFriendsRepository();
    sync = SyncController(
      engine: SyncEngine(
        db: db,
        remote: server,
        userId: 'u1',
        readPhoto: (_) async => Uint8List.fromList([1]),
      ),
      retryAfter: const Duration(milliseconds: 40),
    );
    addTearDown(sync.dispose);
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(signedInStatus),
        ),
        appDatabaseProvider.overrideWithValue(db),
        syncControllerProvider.overrideWithValue(sync),
        friendsRepositoryProvider.overrideWithValue(friends),
      ],
    );
    addTearDown(container.dispose);
    habit = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Run',
      icon: 'move',
      color: '#E8472A',
    );
    await db.checkInsDao.checkIn(
      habitId: habit,
      userId: 'u1',
      date: _day,
      photoPath: 'photos/a.jpg',
    );
    await db.sharedPhotosDao.share(
      userId: 'u1',
      habitId: habit,
      date: _day,
      photoPath: 'photos/a.jpg',
    );
  });

  Future<StopSharingResult> stop({bool onServer = false}) => container
      .read(stopSharingProvider)
      .call(habitId: habit, date: _day, onServer: onServer);

  test('online: gone from the server', () async {
    await sync.syncNow();
    expect(server.posts, hasLength(1));

    expect(await stop(), StopSharingResult.done);

    expect(server.posts, isEmpty);
    expect(server.uploads, isEmpty);
  });

  test('offline: later, by itself', () async {
    await sync.syncNow();
    server.failWith = const SocketException('x');

    expect(await stop(), StopSharingResult.whenOnline);
    expect(server.posts, hasLength(1));

    server.failWith = null;
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(server.posts, isEmpty);
    expect(server.uploads, isEmpty);
  });

  test('a server error: keeps trying', () async {
    await sync.syncNow();
    server.removeFailWith = Exception('boom');

    expect(await stop(), StopSharingResult.keepsTrying);

    server.removeFailWith = null;
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(server.posts, isEmpty);
  });

  test('still waiting to upload: done, even offline', () async {
    server.failWith = const SocketException('x');

    expect(await stop(), StopSharingResult.done);
    expect(await db.sharedPhotosDao.pending('u1'), isEmpty);
  });

  test('from another phone: waits for the server', () async {
    await db.delete(db.sharedPhotos).go();
    server.failWith = const SocketException('x');

    expect(await stop(onServer: true), StopSharingResult.whenOnline);
  });

  test('the list leaves out what is already taken back', () async {
    friends.shared.addAll([
      SharedPost(id: 'p1', habitId: habit, habitName: 'Run', date: _day),
      SharedPost(
        id: 'p2',
        habitId: habit,
        habitName: 'Run',
        date: _day.addDays(-1),
      ),
      SharedPost(id: 'p3', habitId: 'h2', habitName: 'Read', date: _day),
    ]);
    await db.sharedPhotosDao.stopSharing(
      userId: 'u1',
      habitId: habit,
      date: _day,
    );
    await db.sharedPhotosDao.stopSharing(userId: 'u1', habitId: 'h2');

    final sub = container.listen(mySharedPhotosProvider, (_, _) {});
    addTearDown(sub.close);
    final posts = await container.read(mySharedPhotosProvider.future);

    expect([for (final p in posts) p.id], ['p2']);
  });
}
