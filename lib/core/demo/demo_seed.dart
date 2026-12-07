import 'dart:math';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/utils/local_date.dart';

/// Fills [db] with the prototype's three habits and a year of check-ins
/// ending on [today]. Deterministic, so every demo launch looks the same.
///
/// * Morning run: a 34-day streak up to today (the prototype's "34 DAYS").
/// * Read 20 pages: 12 days up to today.
/// * Journal one line: on and off, not done today.
/// * Earlier months are sparser, so the grid brightens towards today.
Future<void> seedDemoData(
  AppDatabase db, {
  required LocalDate today,
  required String userId,
}) async {
  final random = Random(42);
  final start = today.addDays(-370);
  final createdAt = start.toDateTime().toUtc();

  final habits = [
    (name: 'Morning run', icon: 'run', color: '#E8472A', streak: 34),
    (name: 'Read 20 pages', icon: 'book', color: '#2AA8E8', streak: 12),
    (name: 'Journal one line', icon: 'pen', color: '#8B5CF6', streak: 0),
  ];

  final ids = <String>[];
  for (final h in habits) {
    ids.add(
      await db.habitsDao.createHabit(
        userId: userId,
        name: h.name,
        icon: h.icon,
        color: h.color,
        now: createdAt,
      ),
    );
  }

  await db.batch((batch) {
    for (var ago = 370; ago >= 0; ago--) {
      final day = today.addDays(-ago);
      // Per habit: 0.1 a year ago → 0.45 recently, so the grid brightens
      // towards today.
      final chance = 0.1 + 0.35 * (1 - ago / 370);
      for (final (i, h) in habits.indexed) {
        final inStreak = ago < h.streak;
        final brokeStreak = ago == h.streak; // the day before the streak
        final isJournalToday = i == 2 && ago == 0;
        final checked =
            inStreak ||
            (!brokeStreak && !isJournalToday && random.nextDouble() < chance);
        if (!checked) continue;
        final at = day.toDateTime().add(const Duration(hours: 7)).toUtc();
        batch.insert(
          db.checkIns,
          CheckInsCompanion.insert(
            id: 'demo-${ids[i]}-${day.iso}',
            habitId: ids[i],
            userId: userId,
            checkedDate: day.iso,
            createdAt: at,
            updatedAt: at,
          ),
        );
      }
    }
  });
}
