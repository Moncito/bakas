import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/nightly/domain/nightly.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show StreamProviderFamily;

// Hand-written: riverpod_generator can't reference Drift's generated types.

/// The signed-in user's "How was today?" entry for a day (`yyyy-MM-dd`).
final StreamProviderFamily<DayEntryRow?, String> dayEntryProvider =
    StreamProvider.autoDispose.family<DayEntryRow?, String>((ref, iso) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(null);
      return ref
          .watch(appDatabaseProvider)
          .dayEntriesDao
          .watchEntry(user.userId, LocalDate.parse(iso));
    });

/// Whether to show "How was today?" now: night hours, signed in, and not
/// yet shown for this night's day (answered or skipped). It shows once a
/// night, on opening the app.
final StreamProvider<bool> askTonightProvider = StreamProvider<bool>((ref) {
  final user = ref.watch(signedInUserProvider);
  if (user == null || !ref.watch(ambientNightProvider)) {
    return Stream.value(false);
  }
  final day = nightlyDayFor(ref.watch(clockProvider)());
  return ref
      .watch(appDatabaseProvider)
      .settingsDao
      .watchValue(nightlyAskedKey(user.userId))
      .map((asked) => asked != day.iso);
});

/// Remembers that tonight's prompt was shown, so it won't show again.
Future<void> markAskedTonight(WidgetRef ref) async {
  final user = ref.read(signedInUserProvider);
  if (user == null) return;
  final day = nightlyDayFor(ref.read(clockProvider)());
  await ref
      .read(appDatabaseProvider)
      .settingsDao
      .setValue(nightlyAskedKey(user.userId), day.iso);
}

/// Saves how tonight's day felt.
Future<void> saveTonight(
  WidgetRef ref, {
  required Mood mood,
  String? line,
}) async {
  final user = ref.read(signedInUserProvider);
  if (user == null) return;
  final now = ref.read(clockProvider)();
  await ref
      .read(appDatabaseProvider)
      .dayEntriesDao
      .saveEntry(
        userId: user.userId,
        date: nightlyDayFor(now),
        mood: mood,
        line: line,
        now: now,
      );
}
