import 'package:bakas/core/network/network_status.dart';
import 'package:bakas/core/sync/shared_photo_uploads.dart';
import 'package:bakas/core/sync/sync_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_network_status.dart';

void main() {
  late FakeNetworkStatus network;
  late List<PhotoUpload> results;
  late List<bool> forced;
  late List<String> shown;
  late SharedPhotoUploads uploads;

  setUp(() {
    network = FakeNetworkStatus(NetworkKind.mobile);
    results = [];
    forced = [];
    shown = [];
    uploads = SharedPhotoUploads(
      upload: (id, {force = false}) async {
        forced.add(force);
        return results.removeAt(0);
      },
      network: network,
      showFailed: shown.add,
    );
  });

  group('afterCheckIn', () {
    test('a real failure asks for the screen, once per photo', () async {
      results = [PhotoUpload.timedOut, PhotoUpload.failed];

      await uploads.afterCheckIn('p1');
      await uploads.afterCheckIn('p1');

      expect(shown, ['p1']);
      expect(forced, [false, false]);
      expect(uploads.failureOf('p1'), UploadFailure.server);
    });

    test('tells the reasons apart', () async {
      results = [
        PhotoUpload.timedOut,
        PhotoUpload.offline,
        PhotoUpload.failed,
      ];

      await uploads.afterCheckIn('a');
      await uploads.afterCheckIn('b');
      await uploads.afterCheckIn('c');

      expect(shown, ['a', 'b', 'c']);
      expect(uploads.failureOf('a'), UploadFailure.weakSignal);
      // A network but no server: "no connection".
      expect(uploads.failureOf('b'), UploadFailure.noConnection);
      expect(uploads.failureOf('c'), UploadFailure.server);
    });

    test('waiting for Wi-Fi on purpose: no screen', () async {
      results = [PhotoUpload.waitingForWifi];

      await uploads.afterCheckIn('p1');

      expect(shown, isEmpty);
      expect(uploads.failureOf('p1'), isNull);
    });

    test(
      'no network at all: no screen (the offline banner covers it)',
      () async {
        network.kind = NetworkKind.none;
        results = [PhotoUpload.offline, PhotoUpload.timedOut];

        await uploads.afterCheckIn('p1');
        await uploads.afterCheckIn('p2');

        expect(shown, isEmpty);
      },
    );

    test('uploaded or gone: no screen', () async {
      results = [PhotoUpload.uploaded, PhotoUpload.gone];

      await uploads.afterCheckIn('p1');
      await uploads.afterCheckIn('p2');

      expect(shown, isEmpty);
    });
  });

  group('retry', () {
    test('forces the upload; null when it went', () async {
      results = [PhotoUpload.failed, PhotoUpload.uploaded];
      await uploads.afterCheckIn('p1');

      expect(await uploads.retry('p1'), isNull);
      expect(forced.last, isTrue);
      expect(uploads.failureOf('p1'), isNull);
    });

    test('says why it failed again', () async {
      network.kind = NetworkKind.none;
      results = [PhotoUpload.offline];

      expect(await uploads.retry('p1'), UploadFailure.noConnection);
      expect(uploads.failureOf('p1'), UploadFailure.noConnection);
    });
  });
}
