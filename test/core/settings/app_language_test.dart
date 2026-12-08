import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/settings/app_language.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';
import '../db/test_database.dart';

void main() {
  group('AppLanguage', () {
    test('reads stored codes', () {
      expect(AppLanguage.fromCode('en'), AppLanguage.en);
      expect(AppLanguage.fromCode('fil'), AppLanguage.fil);
      expect(AppLanguage.fromCode('es'), isNull);
      expect(AppLanguage.fromCode(null), isNull);
    });

    test('maps device locales, Tagalog included', () {
      expect(AppLanguage.fromLocale(const Locale('fil')), AppLanguage.fil);
      expect(AppLanguage.fromLocale(const Locale('tl')), AppLanguage.fil);
      expect(AppLanguage.fromLocale(const Locale('en', 'PH')), AppLanguage.en);
      expect(AppLanguage.fromLocale(const Locale('ja')), AppLanguage.en);
    });
  });

  testWidgets('the app shows the stored language', (tester) async {
    final db = openTestDatabase();
    await tester.runAsync(
      () => db.settingsDao.setValue(SettingsKeys.language, 'fil'),
    );

    await pumpBakasApp(tester, database: db);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    final locale = Localizations.localeOf(
      tester.element(find.byType(Navigator).first),
    );
    expect(locale.languageCode, 'fil');
  });
}
