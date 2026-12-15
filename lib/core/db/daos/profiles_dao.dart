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

  /// Settings › "Friends can see my grid": saved here, pushed by sync.
  ///
  /// Only on a profile already on this phone: a push sends every profile
  /// field, so a row made here from nothing would blank the server's name
  /// and bio. Returns whether it was saved.
  Future<bool> setGridPublic({
    required String userId,
    required bool gridPublic,
    DateTime? now,
  }) async {
    final changed =
        await (update(profiles)..where((p) => p.userId.equals(userId))).write(
          ProfilesCompanion(
            gridPublic: Value(gridPublic),
            pendingPush: const Value(true),
            updatedAt: Value((now ?? DateTime.now()).toUtc()),
          ),
        );
    return changed > 0;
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
    bool gridPublic = true,
  }) => transaction(() async {
    final pending = await pendingProfile(userId);
    if (pending != null) return;
    await into(profiles).insertOnConflictUpdate(
      ProfilesCompanion.insert(
        userId: userId,
        displayName: Value(displayName),
        bio: Value(bio),
        squareLight: Value(squareLight),
        gridPublic: Value(gridPublic),
        pendingPush: const Value(false),
        updatedAt: updatedAt.toUtc(),
      ),
    );
  });
}
