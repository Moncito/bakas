import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

/// The phone's notifications: the daily reminder, and the Android channels
/// push notifications arrive on. Faked in tests.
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

/// [LocalNotifications] on `flutter_local_notifications`.
class PluginNotifications implements LocalNotifications {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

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
