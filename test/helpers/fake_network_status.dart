import 'dart:async';

import 'package:bakas/core/network/network_status.dart';

/// A [NetworkStatus] the test sets: [kind] now, [change] to emit a change.
class FakeNetworkStatus implements NetworkStatus {
  FakeNetworkStatus([this.kind = NetworkKind.wifi]);

  NetworkKind kind;

  final StreamController<NetworkKind> _changes =
      StreamController<NetworkKind>.broadcast();

  /// Switches to [next] and tells listeners.
  void change(NetworkKind next) => _changes.add(kind = next);

  @override
  Future<NetworkKind> current() async => kind;

  @override
  Stream<NetworkKind> get changes => _changes.stream;
}
