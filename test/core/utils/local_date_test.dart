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

  group('LocalDate arithmetic', () {
    LocalDate d(String iso) => LocalDate.parse(iso);

    test('exposes year, month and day', () {
      final date = d('2026-03-07');
      expect((date.year, date.month, date.day), (2026, 3, 7));
    });

    test('ymd rolls over like DateTime', () {
      expect(LocalDate.ymd(2026, 13, 1), d('2027-01-01'));
      expect(LocalDate.ymd(2026, 3, 0), d('2026-02-28'));
    });

    test('addDays crosses months, years and leap days', () {
      expect(d('2026-01-31').addDays(1), d('2026-02-01'));
      expect(d('2026-12-31').addDays(1), d('2027-01-01'));
      expect(d('2028-02-28').addDays(1), d('2028-02-29'));
      expect(d('2027-02-28').addDays(1), d('2027-03-01'));
      expect(d('2026-01-01').addDays(-1), d('2025-12-31'));
      expect(d('2026-12-07').addDays(365), d('2027-12-07'));
    });

    test('daysUntil counts whole calendar days, either direction', () {
      expect(d('2026-12-07').daysUntil(d('2026-12-07')), 0);
      expect(d('2026-12-06').daysUntil(d('2026-12-07')), 1);
      expect(d('2026-12-07').daysUntil(d('2026-12-06')), -1);
      expect(d('2028-01-01').daysUntil(d('2029-01-01')), 366);
    });

    test('weekday is 0 = Sunday … 6 = Saturday', () {
      expect(d('2026-12-06').weekday, 0); // Sunday
      expect(d('2026-12-07').weekday, 1); // Monday
      expect(d('2026-12-12').weekday, 6); // Saturday
    });

    test('startOfWeek is the Sunday on or before the day', () {
      expect(d('2026-12-06').startOfWeek, d('2026-12-06'));
      expect(d('2026-12-12').startOfWeek, d('2026-12-06'));
      expect(d('2027-01-01').startOfWeek, d('2026-12-27'));
    });

    test('isBefore / isAfter compare calendar order', () {
      expect(d('2026-12-06').isBefore(d('2026-12-07')), isTrue);
      expect(d('2026-12-07').isAfter(d('2026-12-06')), isTrue);
      expect(d('2026-12-07').isAfter(d('2026-12-07')), isFalse);
    });

    test('toDateTime is local midnight of that day', () {
      expect(d('2026-12-07').toDateTime(), DateTime(2026, 12, 7));
    });
  });

  group('relativeDay (Groove friendlyDate)', () {
    final today = LocalDate.parse('2026-12-07');

    test('today, yesterday, or other', () {
      expect(relativeDay(today, today: today), RelativeDay.today);
      expect(
        relativeDay(LocalDate.parse('2026-12-06'), today: today),
        RelativeDay.yesterday,
      );
      expect(
        relativeDay(LocalDate.parse('2026-12-05'), today: today),
        RelativeDay.other,
      );
      expect(
        relativeDay(LocalDate.parse('2026-12-08'), today: today),
        RelativeDay.other,
      );
    });
  });
}
