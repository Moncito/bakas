import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/profiles.dart';
import 'package:drift/drift.dart';

part 'profiles_dao.g.dart';

/// The signed-in user's profile on this phone.
@DriftAccessor(tables: [Profiles])
class ProfilesDao extends DatabaseAccessor<AppDatabase>
    with _$ProfilesDaoMixin {
  ProfilesDao(super.attachedDatabase);

  /// [userId]'s profile, or null before the first sync or edit.
  Stream<ProfileRow?> watchProfile(String userId) => (select(
    profiles,
  )..where((p) => p.userId.equals(userId))).watchSingleOrNull();

  /// Saves an edit made on this phone; sync pushes it. Empty text is none.
  Future<void> saveEdit({
    required String userId,
    required String? displayName,
    required String? bio,
    required SquareLight squareLight,
    DateTime? now,
  }) {
    String? clean(String? value) {
      final text = value?.trim();
      return text == null || text.isEmpty ? null : text;
    }

    return into(profiles).insertOnConflictUpdate(
      ProfilesCompanion.insert(
        userId: userId,
        displayName: Value(clean(displayName)),
        bio: Value(clean(bio)),
        squareLight: Value(squareLight),
        pendingPush: const Value(true),
        updatedAt: (now ?? DateTime.now()).toUtc(),
      ),
    );
  }

  /// The edit waiting to go to the server, or null.
  Future<ProfileRow?> pendingProfile(String userId) => (select(
    profiles,
  )..where((p) => p.userId.equals(userId) & p.pendingPush)).getSingleOrNull();

  /// The push of the edit saved at [updatedAt] went through. A newer edit
  /// made meanwhile stays pending.
  Future<void> markPushed(String userId, DateTime updatedAt) =>
      (update(profiles)..where(
            (p) => p.userId.equals(userId) & p.updatedAt.equals(updatedAt),
          ))
          .write(const ProfilesCompanion(pendingPush: Value(false)));

  /// The server's copy, unless an edit here is still waiting to go up.
  Future<void> applyRemote({
    required String userId,
    required String? displayName,
    required String? bio,
    required SquareLight squareLight,
    required DateTime updatedAt,
  }) => transaction(() async {
    final pending = await pendingProfile(userId);
    if (pending != null) return;
    await into(profiles).insertOnConflictUpdate(
      ProfilesCompanion.insert(
        userId: userId,
        displayName: Value(displayName),
        bio: Value(bio),
        squareLight: Value(squareLight),
        pendingPush: const Value(false),
        updatedAt: updatedAt.toUtc(),
      ),
    );
  });
}
