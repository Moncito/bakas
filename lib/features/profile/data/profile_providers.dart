import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Hand-written: riverpod_generator can't reference Drift's generated types.

/// The signed-in user's profile on this phone, or null before the first
/// sync or edit (then the screens fall back to the @username).
final StreamProvider<ProfileRow?> myProfileProvider =
    StreamProvider.autoDispose<ProfileRow?>((ref) {
      final user = ref.watch(signedInUserProvider);
      if (user == null) return Stream.value(null);
      return ref
          .watch(appDatabaseProvider)
          .profilesDao
          .watchProfile(user.userId);
    });
