import 'dart:io';

import 'package:bakas/core/media/photo_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late Directory camera;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('bakas_docs');
    camera = await Directory.systemTemp.createTemp('bakas_camera');
    addTearDown(() async {
      await root.delete(recursive: true);
      await camera.delete(recursive: true);
    });
  });

  PhotoStore storeReturning(String? picked, [List<PhotoSource>? asked]) =>
      PhotoStore(
        root: root,
        picker: (source) async {
          asked?.add(source);
          return picked;
        },
      );

  test('keeps a private copy under photos/ with a relative path', () async {
    final picked = File('${camera.path}/IMG_2041.jpg');
    await picked.writeAsBytes([1, 2, 3]);
    final asked = <PhotoSource>[];

    final path = await storeReturning(picked.path, asked).add(
      PhotoSource.camera,
    );

    expect(asked, [PhotoSource.camera]);
    expect(path, matches(RegExp(r'^photos/[0-9a-f-]{36}\.jpg$')));
    final copy = File('${root.path}/$path');
    expect(copy.readAsBytesSync(), [1, 2, 3]);
    // A copy: the picker's temp file is not what we keep.
    expect(copy.path, isNot(picked.path));
  });

  test('cancelling keeps nothing', () async {
    expect(await storeReturning(null).add(PhotoSource.gallery), isNull);
    expect(Directory('${root.path}/$photoFolder').existsSync(), isFalse);
  });

  test(
    'remove deletes the stored photo, and tolerates a missing one',
    () async {
      final picked = File('${camera.path}/a.jpg')..writeAsBytesSync([9]);
      final store = storeReturning(picked.path);
      final path = (await store.add(PhotoSource.gallery))!;

      await store.remove(path);
      expect(store.resolve(path).existsSync(), isFalse);
      await store.remove(path); // no error the second time
    },
  );

  test('resolve joins the root and the relative path', () {
    expect(
      resolvePhoto(Directory('/docs'), 'photos/x.jpg').path,
      '/docs/photos/x.jpg',
    );
  });

  test('photos are resized to ~1600 px at ~70 % (low-data mode)', () {
    expect(maxPhotoSide, 1600);
    expect(photoQuality, 70);
  });
}
