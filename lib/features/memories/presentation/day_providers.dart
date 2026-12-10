import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/memories/domain/day_memory.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show StreamProviderFamily;

// Hand-written: riverpod_generator can't reference Drift's generated types.

/// Everything the signed-in user left on one day (keyed by `yyyy-MM-dd`),
/// live.
final StreamProviderFamily<DayMemory, String> dayMemoryProvider = StreamProvider
    .autoDispose
    .family<DayMemory, String>((ref, iso) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(DayMemory.from(const []));
      return ref
          .watch(appDatabaseProvider)
          .checkInsDao
          .watchDayWithHabits(user.userId, LocalDate.parse(iso))
          .map(DayMemory.from);
    });
