import 'dart:async';

import 'package:bakas/core/notifications/local_notifications.dart';
import 'package:bakas/core/utils/local_date.dart';

/// In-memory [LocalNotifications]: records what would be scheduled.
class FakeNotifications implements LocalNotifications {
  FakeNotifications({this.openedWith});

  /// The memory whose notification started the app.
  final LocalDate? openedWith;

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

  /// The "On this day" notifications currently "scheduled".
  List<MemoryNotification> memories = [];
  String? memoriesTitle;
  int memoryReplacements = 0;
  final _memoryTaps = StreamController<LocalDate>.broadcast();

  void tapMemory(String iso) => _memoryTaps.add(LocalDate.parse(iso));

  @override
  Future<void> replaceMemories(
    List<MemoryNotification> memories, {
    required String title,
    required String channel,
  }) async {
    memoryReplacements++;
    memoriesTitle = title;
    this.memories = memories;
  }

  @override
  Future<void> cancelMemories() async => memories = [];

  @override
  Stream<LocalDate> get memoryTaps async* {
    if (openedWith case final day?) yield day;
    yield* _memoryTaps.stream;
  }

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
