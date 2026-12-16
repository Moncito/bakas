import 'dart:io';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/sync/sync_controller.dart';
import 'package:bakas/core/sync/sync_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../db/test_database.dart';
import 'fake_sync_server.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeSyncServer server;
  late AppDatabase db;
  late SyncController controller;

  setUp(() {
    server = FakeSyncServer();
    db = openTestDatabase();
    controller = SyncController(
      engine: SyncEngine(
        db: db,
        remote: server,
        userId: 'u1',
        readPhoto: (_) async => null,
      ),
      debounce: const Duration(milliseconds: 20),
      retryAfter: const Duration(milliseconds: 60),
    );
    addTearDown(controller.dispose);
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
}
