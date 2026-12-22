import 'dart:io';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/auth/domain/auth_failure.dart';
import 'package:bakas/features/profile/data/account_deletion.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_analytics.dart';
import '../../../helpers/fake_auth_repository.dart';
import '../../../helpers/fake_voice.dart';

void main() {
  late AppDatabase db;
  late FakeAuthRepository auth;
  late Directory root;
  late AccountDeletion deletion;
  late FakeAnalytics analytics;

  setUp(() async {
    db = openTestDatabase();
    auth = FakeAuthRepository(signedInStatus);
    root = Directory.systemTemp.createTempSync('bakas_delete');
    addTearDown(() => root.deleteSync(recursive: true));
    analytics = FakeAnalytics();
    deletion = AccountDeletion(
      auth: auth,
      db: db,
      analytics: analytics,
      photos: () async => PhotoStore(picker: (_) async => null, root: root),
    );

    final habit = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Morning run',
      icon: 'move',
      color: HabitColor.coral.hex,
    );
    File('${root.path}/photos/a.jpg')
      ..createSync(recursive: true)
      ..writeAsStringSync('jpg');
    await db.checkInsDao.checkIn(
      habitId: habit,
      userId: 'u1',
      date: LocalDate.parse('2026-12-01'),
      photoPath: 'photos/a.jpg',
      voice: testVoiceNote('voice/a.m4a'),
    );
    File('${root.path}/voice/a.m4a')
      ..createSync(recursive: true)
      ..writeAsStringSync('m4a');
  });

  test('deletes on the server, erases the phone, then signs out', () async {
    await deletion.delete('u1');

    expect(auth.accountDeleted, isTrue);
    expect(await db.select(db.habits).get(), isEmpty);
    expect(await db.select(db.checkIns).get(), isEmpty);
    expect(File('${root.path}/photos/a.jpg').existsSync(), isFalse);
    expect(File('${root.path}/voice/a.m4a').existsSync(), isFalse);
    expect(auth.signedOut, isTrue);
    expect(analytics.names, [AnalyticsEvent.accountDeleted]);
  });

  test('offline, nothing changes and the session stays', () async {
    auth.failure = const NetworkFailure();

    await expectLater(deletion.delete('u1'), throwsA(isA<NetworkFailure>()));

    expect(await db.select(db.habits).get(), hasLength(1));
    expect(await db.select(db.checkIns).get(), hasLength(1));
    expect(File('${root.path}/photos/a.jpg').existsSync(), isTrue);
    expect(auth.signedOut, isFalse);
    expect(analytics.events, isEmpty);
  });
}
