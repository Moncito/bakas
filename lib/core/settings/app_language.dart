import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_language.g.dart';

/// The languages Bakas ships in (ARB files in `lib/l10n/arb/`).
enum AppLanguage {
  en,
  fil
  ;

  Locale get locale => Locale(name);

  /// The language stored as [code], or null for anything else.
  static AppLanguage? fromCode(String? code) =>
      values.where((l) => l.name == code).firstOrNull;

  /// The language Bakas shows for the device [locale]: Filipino for `fil`
  /// and `tl`, English otherwise.
  static AppLanguage fromLocale(Locale locale) => switch (locale.languageCode) {
    'fil' || 'tl' => fil,
    _ => en,
  };
}

/// The language picked in the app, or null to follow the phone.
@Riverpod(keepAlive: true)
Stream<AppLanguage?> appLanguage(Ref ref) => ref
    .watch(appDatabaseProvider)
    .settingsDao
    .watchValue(SettingsKeys.language)
    .map(AppLanguage.fromCode);

/// Saves [language] as the app language; the app switches right away.
Future<void> setAppLanguage(WidgetRef ref, AppLanguage language) => ref
    .read(appDatabaseProvider)
    .settingsDao
    .setValue(SettingsKeys.language, language.name);
