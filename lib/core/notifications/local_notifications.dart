import 'dart:async';

import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

/// A notification about the memory of `day`, shown at `at` (local).
typedef MemoryNotification = ({DateTime at, LocalDate day, String body});

/// The phone's notifications: the daily reminder, "On this day", and the
/// Android channels push notifications arrive on. Faked in tests.
abstract interface class LocalNotifications {
  /// Asks to show notifications (the system prompt the first time). Returns
  /// whether they're allowed.
  Future<bool> requestPermission();

  /// Replaces every scheduled reminder with one at each of [times] (local).
  /// [channel] names them in Android's notification settings.
  Future<void> replaceReminders(
    List<DateTime> times, {
    required String title,
    required String body,
    required String channel,
  });

  /// Cancels every scheduled reminder.
  Future<void> cancelReminders();

  /// Replaces every scheduled "On this day" notification (at most one a
  /// day). One already shown stays until it's opened or swiped away.
  Future<void> replaceMemories(
    List<MemoryNotification> memories, {
    required String title,
    required String channel,
  });

  /// Cancels every "On this day" notification, shown ones included.
  Future<void> cancelMemories();

  /// The days of tapped "On this day" notifications, starting with the one
  /// that started the app, if any.
  Stream<LocalDate> get memoryTaps;

  /// Makes the Android channels for friends' activity, or renames them: one
  /// with sound, and one without for the night. The `push` Edge Function
  /// picks between them by id.
  Future<void> createFriendsChannels({
    required String name,
    required String quietName,
  });
}

/// Reminder ids: one per day ahead, so replacing them is a fixed range.
const int _firstReminderId = 100;
const int _maxReminders = 14;

/// "On this day" ids: one per calendar day, so replacing the scheduled ones
/// leaves today's, already shown, alone. Far more than are scheduled ahead.
const int _firstMemoryId = 200;
const int _memoryIds = 100;
const String _memoryPayload = 'memory:';

int _memoryId(DateTime at) =>
    _firstMemoryId +
    DateTime.utc(at.year, at.month, at.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay %
        _memoryIds;

bool _isMemoryId(int id) =>
    id >= _firstMemoryId && id < _firstMemoryId + _memoryIds;

/// [LocalNotifications] on `flutter_local_notifications`.
class PluginNotifications implements LocalNotifications {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;
  final _memoryTaps = StreamController<LocalDate>.broadcast();
  bool _launchRead = false;

  Future<void> _init() => _ready ??= _plugin
      .initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(
            '@mipmap/ic_launcher_monochrome',
          ),
          // Ask only when the reminder is turned on, not at launch.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          final day = _memoryDay(response.payload);
          if (day != null) _memoryTaps.add(day);
        },
      )
      .then((_) {});

  @override
  Future<bool> requestPermission() async {
    await _init();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      return await ios.requestPermissions(alert: true, sound: true) ?? false;
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> replaceReminders(
    List<DateTime> times, {
    required String title,
    required String body,
    required String channel,
  }) async {
    await cancelReminders();
    final details = NotificationDetails(
      android: AndroidNotificationDetails('daily_reminder', channel),
      iOS: const DarwinNotificationDetails(),
    );
    for (final (i, at) in times.take(_maxReminders).indexed) {
      await _plugin.zonedSchedule(
        id: _firstReminderId + i,
        title: title,
        body: body,
        // An exact instant; UTC avoids needing the phone's zone name.
        scheduledDate: tz.TZDateTime.from(at, tz.UTC),
        notificationDetails: details,
        // A few minutes late is fine for a gentle reminder, and needs no
        // exact-alarm permission on Android.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  @override
  Future<void> cancelReminders() async {
    await _init();
    for (var i = 0; i < _maxReminders; i++) {
      await _plugin.cancel(id: _firstReminderId + i);
    }
  }

  @override
  Future<void> replaceMemories(
    List<MemoryNotification> memories, {
    required String title,
    required String channel,
  }) async {
    await _init();
    for (final pending in await _plugin.pendingNotificationRequests()) {
      if (_isMemoryId(pending.id)) await _plugin.cancel(id: pending.id);
    }
    final details = NotificationDetails(
      android: AndroidNotificationDetails('on_this_day', channel),
      iOS: const DarwinNotificationDetails(),
    );
    for (final memory in memories) {
      await _plugin.zonedSchedule(
        id: _memoryId(memory.at),
        title: title,
        body: memory.body,
        payload: '$_memoryPayload${memory.day.iso}',
        scheduledDate: tz.TZDateTime.from(memory.at, tz.UTC),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  @override
  Future<void> cancelMemories() async {
    await _init();
    final ids = {
      for (final n in await _plugin.pendingNotificationRequests()) n.id,
      for (final n in await _plugin.getActiveNotifications()) ?n.id,
    };
    for (final id in ids.where(_isMemoryId)) {
      await _plugin.cancel(id: id);
    }
  }

  @override
  Stream<LocalDate> get memoryTaps async* {
    await _init();
    if (!_launchRead) {
      _launchRead = true;
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch != null && launch.didNotificationLaunchApp) {
        final day = _memoryDay(launch.notificationResponse?.payload);
        if (day != null) yield day;
      }
    }
    yield* _memoryTaps.stream;
  }

  static LocalDate? _memoryDay(String? payload) {
    if (payload == null || !payload.startsWith(_memoryPayload)) return null;
    try {
      return LocalDate.parse(payload.substring(_memoryPayload.length));
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> createFriendsChannels({
    required String name,
    required String quietName,
  }) async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      AndroidNotificationChannel('friends', name),
    );
    await android?.createNotificationChannel(
      AndroidNotificationChannel(
        'friends_quiet',
        quietName,
        importance: Importance.low,
        playSound: false,
        enableVibration: false,
      ),
    );
  }
}

/// The phone's notifications. Overridden in tests.
final Provider<LocalNotifications> localNotificationsProvider =
    Provider<LocalNotifications>((ref) => PluginNotifications());
