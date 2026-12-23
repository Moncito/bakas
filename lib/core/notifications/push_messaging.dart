import 'dart:async';
import 'dart:io';

import 'package:bakas/core/demo/demo_mode.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Notifications sent from the server, through Firebase. Faked in tests.
abstract interface class PushMessaging {
  /// Whether this build and phone can get them. The rest does nothing, or
  /// throws, when they can't.
  Future<bool> get available;

  /// Lets notifications reach this phone and returns its Firebase
  /// Installation ID, to send them to. Needs the network.
  Future<String> register();

  /// New IDs, when Firebase changes the one [register] gave.
  Stream<String> get newIds;

  /// Nothing reaches this phone until [register] is called again. Needs the
  /// network.
  Future<void> unregister();

  /// The data of each notification tapped, also the one that started the
  /// app.
  Stream<Map<String, Object?>> get taps;
}

/// [PushMessaging] on `firebase_messaging`.
///
/// Android only for now: iPhones need the paid Apple Developer Program
/// (PROJECT_PLAN.md §5.1). Builds without `android/app/google-services.json`
/// have no Firebase project, so they go without.
class FirebasePush implements PushMessaging {
  static const Duration _timeout = Duration(seconds: 30);

  Future<bool>? _available;
  String? _id;
  final _registered = StreamController<String>.broadcast();
  final _newIds = StreamController<String>.broadcast();

  @override
  Future<bool> get available => _available ??= _start();

  Future<bool> _start() async {
    if (kDemoMode || !Platform.isAndroid) return false;
    try {
      await Firebase.initializeApp();
      // Lives as long as the app.
      FirebaseMessaging.instance.onRegistered.listen(_onRegistered);
      return true;
    } on Object catch (error) {
      debugPrint('No push in this build: $error');
      return false;
    }
  }

  /// Also hears every [register] call finish, with the same ID as before.
  void _onRegistered(String id) {
    final changed = _id != null && _id != id;
    _id = id;
    _registered.add(id);
    if (changed) _newIds.add(id);
  }

  @override
  Future<String> register() async {
    final id = _registered.stream.first.timeout(_timeout);
    // If register() throws, nobody is left waiting for the ID.
    unawaited(id.then<void>((_) {}, onError: (_) {}));
    await FirebaseMessaging.instance.register();
    return id;
  }

  @override
  Stream<String> get newIds => _newIds.stream;

  @override
  Future<void> unregister() => FirebaseMessaging.instance.unregister();

  @override
  Stream<Map<String, Object?>> get taps async* {
    if (!await available) return;
    final first = await FirebaseMessaging.instance.getInitialMessage();
    if (first != null) yield first.data;
    yield* FirebaseMessaging.onMessageOpenedApp.map((m) => m.data);
  }
}

/// Push notifications. Overridden in tests.
final Provider<PushMessaging> pushMessagingProvider = Provider<PushMessaging>(
  (ref) => FirebasePush(),
);

/// Whether this build and phone can get push notifications.
final FutureProvider<bool> pushAvailableProvider = FutureProvider<bool>(
  (ref) => ref.watch(pushMessagingProvider).available,
);
