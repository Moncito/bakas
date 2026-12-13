import 'dart:async';
import 'dart:ui';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/notifications/local_notifications.dart';
import 'package:bakas/core/settings/app_language.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/reminders/domain/reminder_schedule.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show StreamProviderFamily;

/// Whether the daily reminder is on (off until turned on in Settings).
final StreamProvider<bool> reminderEnabledProvider = StreamProvider<bool>(
  (ref) => ref
      .watch(appDatabaseProvider)
      .settingsDao
      .watchValue(SettingsKeys.reminderEnabled)
      .map((value) => value == 'true'),
);

/// The daily reminder's time (6:00 AM until changed).
final StreamProvider<ReminderTime> reminderTimeProvider =
    StreamProvider<ReminderTime>(
      (ref) => ref
          .watch(appDatabaseProvider)
          .settingsDao
          .watchValue(SettingsKeys.reminderTime)
          .map((value) => decodeReminderTime(value) ?? defaultReminderTime),
    );

/// Whether the user (by id) has checked in anything today.
final StreamProviderFamily<bool, String> checkedInTodayProvider = StreamProvider
    .autoDispose
    .family<bool, String>((ref, userId) {
      final today = LocalDate.fromDateTime(ref.watch(clockProvider)());
      return ref
          .watch(appDatabaseProvider)
          .checkInsDao
          .watchDay(userId, today)
          .map((checkIns) => checkIns.isNotEmpty);
    });

/// Turns the reminder on — asking the phone first. Returns false (and
/// leaves it off) if notifications aren't allowed.
Future<bool> turnReminderOn(WidgetRef ref) async {
  final allowed = await ref
      .read(localNotificationsProvider)
      .requestPermission();
  if (allowed) {
    await ref
        .read(appDatabaseProvider)
        .settingsDao
        .setValue(SettingsKeys.reminderEnabled, 'true');
  }
  return allowed;
}

/// Turns the reminder off.
Future<void> turnReminderOff(WidgetRef ref) => ref
    .read(appDatabaseProvider)
    .settingsDao
    .setValue(SettingsKeys.reminderEnabled, 'false');

/// Sets the reminder's time.
Future<void> setReminderTime(WidgetRef ref, ReminderTime time) => ref
    .read(appDatabaseProvider)
    .settingsDao
    .setValue(SettingsKeys.reminderTime, encodeReminderTime(time));

/// Keeps the phone's scheduled reminders in step with the setting, the
/// time, today's check-ins, the app language and who is signed in. Watched
/// by the app root; also refreshes whenever the app comes back to the
/// front (a new day may have started).
final Provider<void> reminderSchedulerProvider = Provider<void>((ref) {
  final resume = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(resume.dispose);

  final enabled = ref.watch(reminderEnabledProvider).value;
  final time = ref.watch(reminderTimeProvider).value;
  final user = ref.watch(signedInUserProvider);
  if (enabled == null || time == null) return; // still loading
  final notifications = ref.watch(localNotificationsProvider);
  if (!enabled || user == null) {
    unawaited(notifications.cancelReminders());
    return;
  }
  final doneToday = ref.watch(checkedInTodayProvider(user.userId)).value;
  if (doneToday == null) return;

  final language =
      ref.watch(appLanguageProvider).value ??
      AppLanguage.fromLocale(PlatformDispatcher.instance.locale);
  final l10n = lookupAppLocalizations(language.locale);
  unawaited(
    notifications.replaceReminders(
      reminderTimes(
        now: ref.watch(clockProvider)(),
        time: time,
        doneToday: doneToday,
      ),
      title: l10n.reminderTitle,
      body: l10n.reminderBody,
      channel: l10n.reminderChannel,
    ),
  );
});
