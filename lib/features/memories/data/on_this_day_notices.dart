import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/settings_dao.dart';
import 'package:bakas/core/notifications/local_notifications.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/router/outside_opener.dart';
import 'package:bakas/core/settings/app_language.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/memories/domain/memory_notices.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Values of [SettingsKeys.onThisDayPrompt].
const String _offerDue = 'due';
const String _offerDone = 'done';

StreamProvider<String?> _setting(String key) => StreamProvider<String?>(
  (ref) => ref.watch(appDatabaseProvider).settingsDao.watchValue(key),
);

final StreamProvider<String?> _enabledSetting = _setting(
  SettingsKeys.onThisDay,
);
final StreamProvider<String?> _offerSetting = _setting(
  SettingsKeys.onThisDayPrompt,
);

/// Settings › "On this day": whether memories from the same date notify
/// (off until turned on). Null while loading.
final Provider<bool?> onThisDayEnabledProvider = Provider<bool?>((ref) {
  final setting = ref.watch(_enabledSetting);
  return setting.hasValue ? setting.value == 'true' : null;
});

/// Whether to offer the notifications now: a day was opened from the card,
/// and they were never offered, nor turned on or off in Settings.
final Provider<bool> onThisDayOfferDueProvider = Provider<bool>((ref) {
  final enabled = ref.watch(_enabledSetting);
  return ref.watch(_offerSetting).value == _offerDue &&
      enabled.hasValue &&
      enabled.value == null;
});

/// Turns "On this day" notifications on and off.
final Provider<OnThisDayNotices> onThisDayNoticesProvider =
    Provider<OnThisDayNotices>(OnThisDayNotices.new);

/// See [onThisDayNoticesProvider].
class OnThisDayNotices {
  OnThisDayNotices(this._ref);

  final Ref _ref;

  SettingsDao get _settings => _ref.read(appDatabaseProvider).settingsDao;

  /// Turns them on, asking the phone first. Returns false (and leaves them
  /// off) if notifications aren't allowed.
  Future<bool> turnOn() async {
    final allowed = await _ref
        .read(localNotificationsProvider)
        .requestPermission();
    if (allowed) {
      await _settings.setValue(SettingsKeys.onThisDay, 'true');
      unawaited(
        _ref.read(analyticsProvider).capture(AnalyticsEvent.onThisDayTurnedOn),
      );
    }
    return allowed;
  }

  /// Turns them off.
  Future<void> turnOff() => _settings.setValue(SettingsKeys.onThisDay, 'false');

  /// A day was opened from the "On this day" card. The first time, the
  /// offer follows once Memories is back (see `OnThisDayOffer`).
  void memoryOpened() => unawaited(
    _settings.setIfUnset(SettingsKeys.onThisDayPrompt, _offerDue),
  );

  /// Makes the one-time offer: the phone's permission prompt. Returns
  /// whether they're on now.
  Future<bool> offer() async {
    await _settings.setValue(SettingsKeys.onThisDayPrompt, _offerDone);
    return turnOn();
  }
}

final StreamProvider<Map<String, PastDay>> _pastDaysProvider =
    StreamProvider.autoDispose<Map<String, PastDay>>((ref) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(const {});
      return ref
          .watch(appDatabaseProvider)
          .checkInsDao
          .watchPastDays(user.userId);
    });

/// Schedules one plan at a time, and only when it changed.
class _Scheduler {
  _Scheduler(this._ref);

  final Ref _ref;
  Future<void> _last = Future.value();
  (List<MemoryNotice>, String)? _scheduled;
  bool _cancelled = false;

  SettingsDao get _settings => _ref.read(appDatabaseProvider).settingsDao;
  LocalNotifications get _phone => _ref.read(localNotificationsProvider);

  void _run(Future<void> Function() job) {
    _last = _last.then((_) async {
      try {
        await job();
      } on Object catch (error) {
        debugPrint('Scheduling "On this day" failed: $error');
      }
    });
  }

  void schedule(Map<String, PastDay> past, DateTime now, AppLanguage language) {
    _run(() async {
      _cancelled = false;
      final lastMonth = await _lastMonthNotice(now);
      final notices = memoryNotices(
        now: now,
        past: past,
        lastMonthNotice: lastMonth,
      );
      final code = language.locale.languageCode;
      if (_scheduled case (
        final before,
        final language,
      ) when language == code && listEquals(before, notices)) {
        return;
      }
      await _rememberMonths({
        ?lastMonth,
        for (final notice in notices)
          if (notice.years == 0) LocalDate.fromDateTime(notice.at),
      });
      final l10n = lookupAppLocalizations(language.locale);
      await _phone.replaceMemories(
        [
          for (final (:at, :day, :years) in notices)
            (
              at: at,
              day: day,
              body: years == 0
                  ? l10n.onThisDayNoticeMonth
                  : l10n.onThisDayNoticeYears(years),
            ),
        ],
        title: l10n.onThisDayNoticeTitle,
        channel: l10n.onThisDayNoticeTitle,
      );
      _scheduled = (notices, code);
    });
  }

  void cancel(DateTime now) => _run(() async {
    if (_cancelled) return;
    _scheduled = null;
    await _rememberMonths({?await _lastMonthNotice(now)});
    await _phone.cancelMemories();
    _cancelled = true;
  });

  Future<Set<LocalDate>> _monthNotices() async => {
    for (final iso
        in (await _settings.value(SettingsKeys.onThisDayMonthNotices) ?? '')
            .split(','))
      if (iso.isNotEmpty) LocalDate.parse(iso),
  };

  /// The last "a month ago" notification that already came.
  Future<LocalDate?> _lastMonthNotice(DateTime now) async {
    LocalDate? last;
    for (final day in await _monthNotices()) {
      final came = !DateTime(
        day.year,
        day.month,
        day.day,
        memoryNoticeHour,
      ).isAfter(now);
      if (came && (last == null || day.isAfter(last))) last = day;
    }
    return last;
  }

  /// Writes only what changed: this runs every time the app opens.
  Future<void> _rememberMonths(Set<LocalDate> days) async {
    if (setEquals(days, await _monthNotices())) return;
    await _settings.setValue(
      SettingsKeys.onThisDayMonthNotices,
      days.map((day) => day.iso).join(','),
    );
  }
}

final Provider<_Scheduler> _schedulerProvider = Provider<_Scheduler>(
  _Scheduler.new,
);

/// Keeps the "On this day" notifications scheduled to match the setting,
/// the memories, the app language and who is signed in. Watched by the app
/// root; also looks again whenever the app comes back to the front.
final Provider<void> onThisDaySchedulerProvider = Provider<void>((ref) {
  final resume = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(resume.dispose);

  final enabled = ref.watch(onThisDayEnabledProvider);
  if (enabled == null) return; // still loading
  final scheduler = ref.watch(_schedulerProvider);
  final now = ref.watch(clockProvider)();
  if (!enabled || ref.watch(signedInUserProvider) == null) {
    scheduler.cancel(now);
    return;
  }
  final past = ref.watch(_pastDaysProvider).value;
  if (past == null) return;
  scheduler.schedule(
    past,
    now,
    ref.watch(appLanguageProvider).value ??
        AppLanguage.fromLocale(PlatformDispatcher.instance.locale),
  );
});

/// Opens the day of a tapped "On this day" notification. Watched by the app
/// root.
final Provider<void> onThisDayTapsProvider = Provider<void>((ref) {
  final opener = OutsideOpener(ref);
  final taps = ref
      .watch(localNotificationsProvider)
      .memoryTaps
      .listen(
        (day) => opener.open(
          AppRoute.day,
          pathParameters: {RouteParams.date: day.iso},
        ),
      );
  ref.onDispose(taps.cancel);
});
