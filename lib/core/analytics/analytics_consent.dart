import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/analytics/crash_reports.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Settings › "Share anonymous usage" (on unless turned off). Covers both
/// analytics and crash reports. Device-wide, like the app language.
final StreamProvider<bool> analyticsEnabledProvider = StreamProvider<bool>(
  (ref) => ref
      .watch(appDatabaseProvider)
      .settingsDao
      .watchValue(SettingsKeys.analyticsEnabled)
      .map((value) => value != 'false'),
);

/// Turns sharing anonymous usage on or off.
Future<void> setAnalyticsEnabled(WidgetRef ref, {required bool enabled}) => ref
    .read(appDatabaseProvider)
    .settingsDao
    .setValue(SettingsKeys.analyticsEnabled, '$enabled');

/// Keeps analytics and crash reports in step with the setting and the
/// signed-in account: opted in or out, identified by the account's id while
/// signed in, forgotten on sign-out. Watched by the app root.
final Provider<void> analyticsSyncProvider = Provider<void>((ref) {
  final analytics = ref.watch(analyticsProvider);
  ref.listen(signedInUserProvider, (previous, next) {
    if (previous != null && next == null) unawaited(analytics.reset());
  });

  final enabled = ref.watch(analyticsEnabledProvider).value;
  if (enabled == null) return; // still reading the setting
  crashReportsEnabled = enabled;
  final user = ref.watch(signedInUserProvider);
  unawaited(() async {
    await analytics.setEnabled(enabled: enabled);
    if (enabled && user != null) await analytics.identify(user.userId);
  }());
});
