import 'package:bakas/core/analytics/analytics_consent.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/settings/app_language.dart';
import 'package:bakas/core/sync/sync_controller.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/system_bars.dart';
import 'package:bakas/features/reminders/data/reminders.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Root widget: day/night theme, localization and the app router.
class BakasApp extends ConsumerWidget {
  const BakasApp({super.key, this.locale});

  /// Forces a locale (tests). When null, the language picked in the app
  /// ([appLanguageProvider]) is used, else the device's, else English.
  final Locale? locale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keeps background sync running while someone is signed in.
    ref
      ..watch(syncControllerProvider)
      // Keeps the daily reminder scheduled to match the setting.
      ..watch(reminderSchedulerProvider)
      // Analytics and crash reports follow "Share anonymous usage".
      ..watch(analyticsSyncProvider);
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appTitle,
      theme: AppTheme.day,
      darkTheme: AppTheme.night,
      // Night hours force the night theme; otherwise follow the phone.
      themeMode: ref.watch(ambientNightProvider)
          ? ThemeMode.dark
          : ThemeMode.system,
      debugShowCheckedModeBanner: false,
      locale: locale ?? ref.watch(appLanguageProvider).value?.locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: ref.watch(appRouterProvider),
      // Status and navigation bars follow the day / night theme.
      builder: (context, child) => SystemBars(child: child!),
    );
  }
}
