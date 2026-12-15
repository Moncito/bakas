import 'dart:async';

import 'package:bakas/core/utils/combine_latest.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('emits once both have a value, then on every change', () async {
    final a = StreamController<int>();
    final b = StreamController<String>();
    final values = <String>[];
    final sub = combineLatest2(
      a.stream,
      b.stream,
      (x, y) => '$x$y',
    ).listen(values.add);

    a.add(1);
    await pumpEventQueue();
    expect(values, isEmpty);

    b.add('a');
    a.add(2);
    b.add('b');
    await pumpEventQueue();
    expect(values, ['1a', '2a', '2b']);

    await sub.cancel();
    expect(a.hasListener, isFalse);
    expect(b.hasListener, isFalse);
  });

  test('passes errors on and is done when both are', () async {
    final done = Completer<void>();
    final errors = <Object>[];
    combineLatest2(
      Stream<int>.error(StateError('a')),
      Stream.value(1),
      (x, y) => x + y,
    ).listen((_) {}, onError: errors.add, onDone: done.complete);

    await done.future;
    expect(errors.single, isA<StateError>());
  });
}
