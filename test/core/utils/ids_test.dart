import 'package:bakas/core/utils/ids.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('newId returns RFC 4122 version-4 UUIDs', () {
    final pattern = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    for (var i = 0; i < 100; i++) {
      expect(newId(), matches(pattern));
    }
  });

  test('newId does not repeat', () {
    final ids = {for (var i = 0; i < 1000; i++) newId()};
    expect(ids, hasLength(1000));
  });
}
