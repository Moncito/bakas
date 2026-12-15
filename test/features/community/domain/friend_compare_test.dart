import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/community/domain/friend.dart';
import 'package:bakas/features/community/domain/friend_compare.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = LocalDate.parse('2026-12-06');

Set<LocalDate> _days(List<String> days) => {
  for (final d in days) LocalDate.parse(d),
};

void main() {
  group('firstNameOf', () {
    test('the first word of the display name', () {
      expect(
        firstNameOf(
          const PublicProfile(
            userId: 'u',
            username: 'beasantos',
            displayName: '  Bea   Santos ',
          ),
        ),
        'Bea',
      );
    });

    test('the @username without a display name', () {
      expect(
        firstNameOf(const PublicProfile(userId: 'u', username: 'beasantos')),
        '@beasantos',
      );
      expect(
        firstNameOf(
          const PublicProfile(
            userId: 'u',
            username: 'beasantos',
            displayName: ' ',
          ),
        ),
        '@beasantos',
      );
    });
  });

  group('compareDay', () {
    final theirs = _days(['2026-12-01', '2026-12-02']);
    final mine = _days(['2026-12-02', '2026-12-03']);

    test('sabay, theirs, mine or none', () {
      CompareDay on(String day) =>
          compareDay(LocalDate.parse(day), theirs: theirs, mine: mine);

      expect(on('2026-12-01'), CompareDay.theirs);
      expect(on('2026-12-02'), CompareDay.sabay);
      expect(on('2026-12-03'), CompareDay.mine);
      expect(on('2026-12-04'), CompareDay.none);
    });
  });

  group('sabayDays', () {
    test('counts the days both showed up, up to today', () {
      expect(
        sabayDays(
          theirs: _days([
            '2026-12-01',
            '2026-12-05',
            '2026-12-06',
            '2026-12-07',
          ]),
          mine: _days(['2026-12-05', '2026-12-06', '2026-12-07', '2026-11-01']),
          today: _today,
        ),
        2,
      );
    });

    test('none without overlap', () {
      expect(
        sabayDays(
          theirs: _days(['2026-12-01']),
          mine: const {},
          today: _today,
        ),
        0,
      );
    });
  });
}
