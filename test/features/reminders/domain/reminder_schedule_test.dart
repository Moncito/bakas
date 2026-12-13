import 'package:bakas/features/reminders/domain/reminder_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('reminder time', () {
    test('round-trips as HH:mm', () {
      expect(encodeReminderTime((hour: 6, minute: 0)), '06:00');
      expect(encodeReminderTime((hour: 21, minute: 5)), '21:05');
      expect(decodeReminderTime('21:05'), (hour: 21, minute: 5));
    });

    test('rejects anything else', () {
      expect(decodeReminderTime(null), isNull);
      expect(decodeReminderTime('6:00'), isNull);
      expect(decodeReminderTime('24:00'), isNull);
      expect(decodeReminderTime('12:60'), isNull);
    });
  });

  group('reminderTimes', () {
    const evening = (hour: 20, minute: 30);

    test('a week of reminders, starting today', () {
      final times = reminderTimes(
        now: DateTime(2026, 12, 6, 12),
        time: evening,
        doneToday: false,
      );

      expect(times, hasLength(reminderDaysAhead));
      expect(times.first, DateTime(2026, 12, 6, 20, 30));
      expect(times.last, DateTime(2026, 12, 12, 20, 30));
    });

    test('not today once today is checked in', () {
      final times = reminderTimes(
        now: DateTime(2026, 12, 6, 12),
        time: evening,
        doneToday: true,
      );

      expect(times.first, DateTime(2026, 12, 7, 20, 30));
      expect(times, hasLength(reminderDaysAhead - 1));
    });

    test("not today once today's time has passed", () {
      final times = reminderTimes(
        now: DateTime(2026, 12, 6, 21),
        time: evening,
        doneToday: false,
      );

      expect(times.first, DateTime(2026, 12, 7, 20, 30));
    });

    test('across the end of the month and year', () {
      final times = reminderTimes(
        now: DateTime(2026, 12, 30, 8),
        time: defaultReminderTime,
        doneToday: false,
      );

      expect(times.first, DateTime(2026, 12, 31, 6));
      expect(times[1], DateTime(2027, 1, 1, 6));
    });
  });
}
