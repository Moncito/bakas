import 'package:bakas/core/network/network_status.dart';
import 'package:bakas/core/settings/low_data_mode.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NetworkKind.fromResults', () {
    NetworkKind kind(List<ConnectivityResult> results) =>
        NetworkKind.fromResults(results);

    test('Wi-Fi and ethernet are Wi-Fi, even with a VPN or mobile data', () {
      expect(kind([ConnectivityResult.wifi]), NetworkKind.wifi);
      expect(kind([ConnectivityResult.ethernet]), NetworkKind.wifi);
      expect(
        kind([ConnectivityResult.vpn, ConnectivityResult.wifi]),
        NetworkKind.wifi,
      );
      expect(
        kind([ConnectivityResult.mobile, ConnectivityResult.wifi]),
        NetworkKind.wifi,
      );
    });

    test('mobile data, nothing, and the rest', () {
      expect(kind([ConnectivityResult.mobile]), NetworkKind.mobile);
      expect(
        kind([ConnectivityResult.vpn, ConnectivityResult.mobile]),
        NetworkKind.mobile,
      );
      expect(kind([ConnectivityResult.none]), NetworkKind.none);
      expect(kind([]), NetworkKind.none);
      expect(kind([ConnectivityResult.vpn]), NetworkKind.other);
      expect(kind([ConnectivityResult.bluetooth]), NetworkKind.other);
      expect(kind([ConnectivityResult.other]), NetworkKind.other);
    });
  });

  group('sharedPhotosMayUpload (the Wi-Fi gate)', () {
    test('low-data mode on: only on Wi-Fi', () {
      expect(
        sharedPhotosMayUpload(lowDataMode: true, network: NetworkKind.wifi),
        isTrue,
      );
      for (final kind in [
        NetworkKind.mobile,
        NetworkKind.other,
        NetworkKind.none,
      ]) {
        expect(
          sharedPhotosMayUpload(lowDataMode: true, network: kind),
          isFalse,
          reason: kind.name,
        );
      }
    });

    test('low-data mode off: on any network', () {
      for (final kind in NetworkKind.values) {
        expect(
          sharedPhotosMayUpload(lowDataMode: false, network: kind),
          isTrue,
          reason: kind.name,
        );
      }
    });
  });
}
