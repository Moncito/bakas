import 'package:bakas/core/notifications/local_notifications.dart';

/// In-memory [LocalNotifications]: records what would be scheduled.
class FakeNotifications implements LocalNotifications {
  /// What the phone answers when asked for permission.
  bool allow = true;
  int permissionRequests = 0;

  /// The reminders currently "scheduled", or empty.
  List<DateTime> scheduled = [];
  String? title;
  String? body;
  int cancels = 0;

  /// The Android channels for friends' activity, with and without sound.
  List<String> friendsChannels = [];

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return allow;
  }

  @override
  Future<void> replaceReminders(
    List<DateTime> times, {
    required String title,
    required String body,
    required String channel,
  }) async {
    scheduled = [...times];
    this.title = title;
    this.body = body;
  }

  @override
  Future<void> createFriendsChannels({
    required String name,
    required String quietName,
  }) async {
    friendsChannels = [name, quietName];
  }

  @override
  Future<void> cancelReminders() async {
    cancels++;
    scheduled = [];
  }
}
