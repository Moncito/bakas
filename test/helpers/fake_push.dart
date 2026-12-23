import 'dart:async';

import 'package:bakas/core/notifications/push_devices.dart';
import 'package:bakas/core/notifications/push_messaging.dart';

/// Push without Firebase; [server] stands in for the server's list of phones.
class FakePush implements PushMessaging {
  FakePush({this.works = true, this.openedWith});

  /// Whether this "build" has push.
  final bool works;

  /// The data of the notification that started the app.
  final Map<String, Object?>? openedWith;

  /// The phone's Firebase Installation ID.
  String fid = 'fid-1';

  final FakePushDevices server = FakePushDevices();
  int unregistrations = 0;

  final _newIds = StreamController<String>.broadcast();
  final _taps = StreamController<Map<String, Object?>>.broadcast();

  void tap(Map<String, Object?> data) => _taps.add(data);

  void changeId(String id) => _newIds.add(fid = id);

  @override
  Future<bool> get available async => works;

  @override
  Future<String> register() async => fid;

  @override
  Stream<String> get newIds => _newIds.stream;

  @override
  Future<void> unregister() async => unregistrations++;

  @override
  Stream<Map<String, Object?>> get taps async* {
    if (openedWith case final data?) yield data;
    yield* _taps.stream;
  }
}

/// The server's list of phones, in memory.
class FakePushDevices implements PushDevices {
  /// Makes the server unreachable.
  bool offline = false;

  /// By installation ID.
  final Map<String, ({String language, Duration utcOffset})> phones = {};
  int registrations = 0;

  @override
  Future<void> register({
    required String fid,
    required String language,
    required Duration utcOffset,
  }) async {
    if (offline) throw Exception('offline');
    registrations++;
    phones[fid] = (language: language, utcOffset: utcOffset);
  }

  @override
  Future<void> remove(String fid) async {
    if (offline) throw Exception('offline');
    phones.remove(fid);
  }
}
