import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_database.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = openTestDatabase());

  Future<ProfileRow?> profile() => db.profilesDao.watchProfile('u1').first;

  test('none before the first sync or edit', () async {
    expect(await profile(), isNull);
  });

  test('an edit is kept, trimmed, and waits to go up', () async {
    await db.profilesDao.saveEdit(
      userId: 'u1',
      displayName: '  Sainty ',
      bio: ' ',
      squareLight: SquareLight.blue,
    );

    final p = (await profile())!;
    expect(p.displayName, 'Sainty');
    expect(p.bio, isNull);
    expect(p.squareLight, SquareLight.blue);
    expect(p.pendingPush, isTrue);
    expect(await db.profilesDao.pendingProfile('u1'), isNotNull);
  });

  test('once pushed, the server copy applies again', () async {
    final at = DateTime.utc(2026, 12, 15, 8);
    await db.profilesDao.saveEdit(
      userId: 'u1',
      displayName: 'Sainty',
      bio: null,
      squareLight: SquareLight.coral,
      now: at,
    );
    await db.profilesDao.markPushed('u1', at);

    await db.profilesDao.applyRemote(
      userId: 'u1',
      displayName: 'From the other phone',
      bio: 'Hi',
      squareLight: SquareLight.green,
      updatedAt: at.add(const Duration(minutes: 1)),
    );

    final p = (await profile())!;
    expect(p.displayName, 'From the other phone');
    expect(p.pendingPush, isFalse);
  });

  test('an edit made during a push stays pending', () async {
    final first = DateTime.utc(2026, 12, 15, 8);
    await db.profilesDao.saveEdit(
      userId: 'u1',
      displayName: 'A',
      bio: null,
      squareLight: SquareLight.amber,
      now: first,
    );
    await db.profilesDao.saveEdit(
      userId: 'u1',
      displayName: 'B',
      bio: null,
      squareLight: SquareLight.amber,
      now: first.add(const Duration(seconds: 1)),
    );

    await db.profilesDao.markPushed('u1', first);

    expect((await profile())!.pendingPush, isTrue);
  });
}
