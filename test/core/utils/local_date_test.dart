import 'package:bakas/core/utils/local_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LocalDate', () {
    test('uses the calendar day of the given DateTime, zero-padded', () {
      expect(
        LocalDate.fromDateTime(DateTime(2026, 3, 7, 23, 59)).iso,
        '2026-03-07',
      );
    });

    test('parses valid dates', () {
      expect(LocalDate.parse('2026-12-06').iso, '2026-12-06');
      expect(LocalDate.parse('2028-02-29').iso, '2028-02-29');
    });

    test('rejects malformed and impossible dates', () {
      for (final input in [
        '2026-2-6',
        '06-12-2026',
        '2026-13-01',
        '2026-02-30',
      ]) {
        expect(
          () => LocalDate.parse(input),
          throwsFormatException,
          reason: input,
        );
      }
    });

    test('ISO strings sort in calendar order', () {
      final dates = ['2026-12-06', '2025-01-31', '2026-02-01']..sort();
      expect(dates, ['2025-01-31', '2026-02-01', '2026-12-06']);
    });
  });
}
