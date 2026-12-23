import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_database.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = openTestDatabase());

  group('SettingsDao', () {
    test('a missing key reads as null', () async {
      expect(await db.settingsDao.watchValue('nope').first, isNull);
    });

    test('stores and replaces a value', () async {
      await db.settingsDao.setValue(SettingsKeys.language, 'fil');
      expect(
        await db.settingsDao.watchValue(SettingsKeys.language).first,
        'fil',
      );

      await db.settingsDao.setValue(SettingsKeys.language, 'en');
      expect(
        await db.settingsDao.watchValue(SettingsKeys.language).first,
        'en',
      );
      expect(await db.select(db.settings).get(), hasLength(1));
    });

    test('setIfUnset keeps what is there', () async {
      await db.settingsDao.setIfUnset(SettingsKeys.language, 'fil');
      await db.settingsDao.setIfUnset(SettingsKeys.language, 'en');
      expect(
        await db.settingsDao.watchValue(SettingsKeys.language).first,
        'fil',
      );
    });

    test('watching follows changes', () async {
      final values = db.settingsDao.watchValue(SettingsKeys.language);
      final expectation = expectLater(values, emitsInOrder([null, 'fil']));
      await pumpEventQueue();
      await db.settingsDao.setValue(SettingsKeys.language, 'fil');
      await expectation;
    });
  });
}
