import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the phone is connected through, as far as low-data mode cares
/// (PROJECT_PLAN.md §6.3).
enum NetworkKind {
  /// Wi-Fi, or anything as cheap (ethernet).
  wifi,

  /// Mobile data.
  mobile,

  /// No connection at all.
  none,

  /// Something else (a VPN alone, Bluetooth, satellite, unknown). Treated
  /// like mobile data: it may cost the user.
  other
  ;

  /// Whether large uploads can go now without costing mobile data.
  bool get isWifi => this == wifi;

  /// The kind for connectivity_plus' [results] (a phone can report several
  /// at once, e.g. Wi-Fi and a VPN). Wi-Fi wins, then mobile data.
  static NetworkKind fromResults(List<ConnectivityResult> results) {
    if (results.any(
      (r) => r == ConnectivityResult.wifi || r == ConnectivityResult.ethernet,
    )) {
      return wifi;
    }
    if (results.contains(ConnectivityResult.mobile)) return mobile;
    if (results.every((r) => r == ConnectivityResult.none)) return none;
    return other;
  }
}

/// The phone's network, behind an interface so tests can fake it.
abstract interface class NetworkStatus {
  /// The network right now.
  Future<NetworkKind> current();

  /// Every change of network (may repeat a kind).
  Stream<NetworkKind> get changes;
}

/// [NetworkStatus] from `connectivity_plus`. It tells the kind of link,
/// not whether the internet is reachable through it.
class ConnectivityNetworkStatus implements NetworkStatus {
  ConnectivityNetworkStatus([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  @override
  Future<NetworkKind> current() async {
    try {
      return NetworkKind.fromResults(await _connectivity.checkConnectivity());
    } on Object {
      // Can't tell: assume it may cost data.
      return NetworkKind.other;
    }
  }

  @override
  Stream<NetworkKind> get changes =>
      _connectivity.onConnectivityChanged.map(NetworkKind.fromResults);
}

/// The phone's network. Overridden with a fake in tests.
final Provider<NetworkStatus> networkStatusProvider = Provider<NetworkStatus>(
  (ref) => ConnectivityNetworkStatus(),
);
