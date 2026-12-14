import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/nightly/domain/nightly.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('in the evening it is about today', () {
    expect(
      nightlyDayFor(DateTime(2026, 12, 6, 22, 30)),
      LocalDate.parse('2026-12-06'),
    );
  });

  test('after midnight it is still about the day just lived', () {
    expect(
      nightlyDayFor(DateTime(2026, 12, 7, 1, 4)),
      LocalDate.parse('2026-12-06'),
    );
    expect(
      nightlyDayFor(DateTime(2027, 1, 1, 4, 59)),
      LocalDate.parse('2026-12-31'),
    );
  });

  test('from 5 AM it is a new day', () {
    expect(
      nightlyDayFor(DateTime(2026, 12, 7, 5)),
      LocalDate.parse('2026-12-07'),
    );
  });
}
