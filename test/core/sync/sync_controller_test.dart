import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/network/network_status.dart';
import 'package:bakas/core/sync/sync_controller.dart';
import 'package:bakas/core/sync/sync_engine.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter_test/flutter_test.dart';

import '../db/test_database.dart';
import 'fake_sync_server.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSyncServer server;
  late AppDatabase db;
  late SyncController controller;
  late StreamController<NetworkKind> network;
  late bool onWifi;

  setUp(() {
    server = FakeSyncServer();
    db = openTestDatabase();
    network = StreamController<NetworkKind>.broadcast();
    onWifi = true;
    controller = SyncController(
      engine: SyncEngine(
        db: db,
        remote: server,
        userId: 'u1',
        readPhoto: (_) async => Uint8List.fromList([1, 2, 3]),
        // Low-data mode on.
        mayUploadPhotos: () async => onWifi,
      ),
      networkChanges: network.stream,
      debounce: const Duration(milliseconds: 20),
      retryAfter: const Duration(milliseconds: 60),
    );
    addTearDown(controller.dispose);
    addTearDown(network.close);
  });

  Future<void> settle([int ms = 150]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  Future<String> addHabit(String name) => db.habitsDao.createHabit(
    userId: 'u1',
    name: name,
    icon: 'move',
    color: '#E8472A',
  );

  test('syncs when started', () async {
    await addHabit('Before start');

    controller.start();
    await settle();

    expect(server.habits.values.single['name'], 'Before start');
    expect(controller.lastOutcome, SyncOutcome.synced);
  });

  test('syncs shortly after a local change', () async {
    controller.start();
    await settle();

    await addHabit('Added later');
    await settle();

    expect(server.habits.values.single['name'], 'Added later');
  });

  test('runs never overlap; a request during a run queues one more', () async {
    await addHabit('First');
    final first = controller.syncNow();
    final second = controller.syncNow();

    expect(identical(first, second), isTrue);
    expect(await first, SyncOutcome.synced);
  });

  test('retries after going offline', () async {
    await addHabit('Offline at first');
    server.failWith = const SocketException('offline');

    controller.start();
    await settle(30);
    expect(controller.lastOutcome, SyncOutcome.offline);
    // Home's banner listens to this.
    expect(controller.status.value, SyncOutcome.offline);

    server.failWith = null;
    await settle();

    expect(controller.lastOutcome, SyncOutcome.synced);
    expect(server.habits, hasLength(1));
  });

  Future<String> shareToday(String habitId) async {
    final day = LocalDate.ymd(2026, 12, 9);
    await db.checkInsDao.checkIn(
      habitId: habitId,
      userId: 'u1',
      date: day,
      photoPath: 'photos/a.jpg',
    );
    return db.sharedPhotosDao.share(
      userId: 'u1',
      habitId: habitId,
      date: day,
      photoPath: 'photos/a.jpg',
    );
  }

  group('Wi-Fi', () {
    test('joining Wi-Fi uploads photos held back on mobile data', () async {
      onWifi = false;
      await shareToday(await addHabit('Run'));
      controller.start();
      await settle();
      expect(server.checkIns, hasLength(1));
      expect(server.posts, isEmpty);

      onWifi = true;
      network.add(NetworkKind.wifi);
      await settle();

      expect(server.posts, hasLength(1));
      expect(await db.sharedPhotosDao.hasPending('u1'), isFalse);
    });

    test(
      'runs once per change to Wi-Fi, and not with nothing waiting',
      () async {
        onWifi = false;
        await shareToday(await addHabit('Run'));
        controller.start();
        await settle();
        final calls = server.upsertCalls;

        // Mobile data, and repeats of the same network: nothing new.
        network
          ..add(NetworkKind.mobile)
          ..add(NetworkKind.mobile);
        await settle();
        expect(server.upsertCalls, calls);

        onWifi = true;
        network
          ..add(NetworkKind.wifi)
          ..add(NetworkKind.wifi)
          ..add(NetworkKind.wifi);
        await settle();
        expect(server.posts, hasLength(1));
        expect(server.uploadCalls, 1);

        // Back and forth with nothing waiting: no run.
        final after = server.upsertCalls;
        network
          ..add(NetworkKind.mobile)
          ..add(NetworkKind.wifi);
        await settle();
        expect(server.upsertCalls, after);
        expect(server.uploadCalls, 1);
      },
    );
  });

  group('uploadSharedPhoto', () {
    test('waits for Wi-Fi unless forced', () async {
      onWifi = false;
      final id = await shareToday(await addHabit('Run'));

      expect(
        await controller.uploadSharedPhoto(id),
        PhotoUpload.waitingForWifi,
      );
      expect(
        await controller.uploadSharedPhoto(id, force: true),
        PhotoUpload.uploaded,
      );
      expect(server.posts, hasLength(1));
    });

    test('takes turns with sync runs', () async {
      final id = await shareToday(await addHabit('Run'));
      server.uploadDelay = const Duration(milliseconds: 30);

      final run = controller.syncNow();
      final upload = controller.uploadSharedPhoto(id);

      expect(await run, SyncOutcome.synced);
      // The run uploaded it; the single upload, after it, finds it done.
      expect(await upload, PhotoUpload.uploaded);
      expect(server.uploadCalls, 1);
    });
  });
}
