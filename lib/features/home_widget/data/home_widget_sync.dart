import 'dart:async';
import 'dart:ui';

import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/app_router.dart';
import 'package:bakas/core/settings/app_language.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/habits/data/freeze_providers.dart';
import 'package:bakas/features/habits/presentation/home_providers.dart';
import 'package:bakas/features/home_widget/data/phone_home_widget.dart';
import 'package:bakas/features/home_widget/domain/home_widget_days.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the home-screen widget should show now, or null while loading.
final Provider<String?> homeWidgetJsonProvider = Provider.autoDispose<String?>((
  ref,
) {
  final language =
      ref.watch(appLanguageProvider).value ??
      AppLanguage.fromLocale(PlatformDispatcher.instance.locale);
  final l10n = lookupAppLocalizations(language.locale);
  if (ref.watch(signedInUserProvider) == null) {
    return signedOutHomeWidgetJson(l10n);
  }

  final habits = ref.watch(homeHabitsProvider).value;
  final checkIns = ref.watch(homeCheckInsProvider).value;
  final frozen = ref.watch(frozenDaysProvider).value;
  if (habits == null || checkIns == null || frozen == null) return null;
  final today = ref.watch(todayProvider);
  final doneIds = {
    for (final c in checkIns)
      if (c.checkedDate == today.iso) c.habitId,
  };
  return homeWidgetJson(
    l10n: l10n,
    today: today,
    checkIns: [for (final c in checkIns) LocalDate.parse(c.checkedDate)],
    frozen: allFrozenDays(frozen),
    habits: habits.length,
    doneToday: habits.where((h) => doneIds.contains(h.id)).length,
  );
});

/// Keeps the home-screen widget in step with the grid, the streak, the app
/// language and who is signed in. Watched by the app root.
final Provider<void> homeWidgetSyncProvider = Provider<void>((ref) {
  final json = ref.watch(homeWidgetJsonProvider);
  if (json == null) return;
  unawaited(
    ref
        .watch(phoneHomeWidgetProvider)
        .show(json, midnights: homeWidgetMidnights(ref.watch(todayProvider))),
  );
});

/// Screens a tap on the widget doesn't close: something unsaved may be on
/// them, or they lead to Today by themselves.
const Set<AppRoute> _staysOpen = {
  AppRoute.splash,
  AppRoute.username,
  AppRoute.firstHabit,
  AppRoute.firstSquare,
  AppRoute.permissions,
  AppRoute.checkIn,
  AppRoute.camera,
  AppRoute.voiceRecord,
  AppRoute.placeIntro,
  AppRoute.night,
  AppRoute.createHabit,
  AppRoute.editHabit,
  AppRoute.editProfile,
};

/// Opens Today when the widget is tapped. Watched by the app root.
final Provider<void> homeWidgetTapsProvider = Provider<void>((ref) {
  final taps = ref.watch(phoneHomeWidgetProvider).taps.listen((_) {
    final router = ref.read(appRouterProvider);
    final open = AppRoute.values.asNameMap()[router.state.topRoute?.name];
    if (_staysOpen.contains(open)) return;
    router.goNamed(AppRoute.home.name);
  });
  ref.onDispose(taps.cancel);
});
