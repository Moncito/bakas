import 'package:bakas/core/analytics/analytics_consent.dart';
import 'package:bakas/core/place/day_context.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/settings/app_language.dart';
import 'package:bakas/core/sync/shared_photo_uploads.dart';
import 'package:bakas/core/sync/sync_controller.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/system_bars.dart';
import 'package:bakas/features/community/data/friends_activity.dart';
import 'package:bakas/features/home_widget/data/home_widget_sync.dart';
import 'package:bakas/features/memories/data/on_this_day_notices.dart';
import 'package:bakas/features/reminders/data/reminders.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The largest text scale Bakas applies; every screen is checked to fit
/// at it (test/accessibility).
const double maxTextScale = 2;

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
      // Uploads a shared photo right after its check-in.
      ..watch(sharedPhotoUploadsProvider)
      // Looks up the weather for check-ins with a place.
      ..watch(dayContextProvider)
      // Keeps the daily reminder scheduled to match the setting.
      ..watch(reminderSchedulerProvider)
      // Keeps the home-screen widget up to date; a tap on it opens Today.
      ..watch(homeWidgetSyncProvider)
      ..watch(homeWidgetTapsProvider)
      // Notifications about friends' activity: this phone's registration,
      // the one-time offer and taps.
      ..watch(pushRegistrationProvider)
      ..watch(friendsActivityPromptProvider)
      ..watch(pushTapsProvider)
      // Schedules "On this day" notifications; a tap on one opens its day.
      ..watch(onThisDaySchedulerProvider)
      ..watch(onThisDayTapsProvider)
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
      // Text grows with the phone's setting up to 2× (the screens are
      // checked to fit there); headlines grow less (EmphasizedText).
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: maxTextScale),
        ),
        child: SystemBars(child: child!),
      ),
    );
  }
}
