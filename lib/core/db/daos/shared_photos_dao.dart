import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/photo_removals.dart';
import 'package:bakas/core/db/tables/shared_photos.dart';
import 'package:bakas/core/utils/ids.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:drift/drift.dart';

part 'shared_photos_dao.g.dart';

/// The outboxes of check-in photos shared with followers ([SharedPhotos])
/// and of those to take back ([PhotoRemovals]).
@DriftAccessor(tables: [SharedPhotos, PhotoRemovals])
class SharedPhotosDao extends DatabaseAccessor<AppDatabase>
    with _$SharedPhotosDaoMixin {
  SharedPhotosDao(super.attachedDatabase);

  /// Queues [photoPath] (the check-in's photo) to be shared for [habitId]
  /// on [date], with followers and the [communityIds] (server ids) too.
  /// Sharing the same habit and day again replaces the photo and the
  /// communities and queues it again, keeping the id (the server post's).
  /// Returns the row's id.
  Future<String> share({
    required String userId,
    required String habitId,
    required LocalDate date,
    required String photoPath,
    List<String> communityIds = const [],
    String Function()? id,
    DateTime? now,
  }) => transaction(() async {
    final existing =
        await (select(sharedPhotos)..where(
              (s) => s.habitId.equals(habitId) & s.date.equals(date.iso),
            ))
            .getSingleOrNull();
    if (existing != null) {
      await (update(
        sharedPhotos,
      )..where((s) => s.id.equals(existing.id))).write(
        SharedPhotosCompanion(
          photoPath: Value(photoPath),
          communityIds: Value(storeCommunityIds(communityIds)),
          uploadedAt: const Value(null),
        ),
      );
      return existing.id;
    }
    final rowId = (id ?? newId)();
    await into(sharedPhotos).insert(
      SharedPhotosCompanion.insert(
        id: rowId,
        userId: userId,
        habitId: habitId,
        date: date.iso,
        photoPath: photoPath,
        createdAt: (now ?? DateTime.now()).toUtc(),
        communityIds: Value(storeCommunityIds(communityIds)),
      ),
    );
    return rowId;
  });

  /// [userId]'s shared photos not uploaded yet, oldest first.
  Future<List<SharedPhotoRow>> pending(String userId) =>
      (select(sharedPhotos)
            ..where((s) => s.userId.equals(userId) & s.uploadedAt.isNull())
            ..orderBy([(s) => OrderingTerm.asc(s.createdAt)]))
          .get();

  /// The queued row [id], or null if it was dropped.
  Future<SharedPhotoRow?> byId(String id) => (select(
    sharedPhotos,
  )..where((s) => s.id.equals(id))).getSingleOrNull();

  /// Whether any of [userId]'s shared photos wait to be uploaded or taken
  /// back.
  Future<bool> hasPending(String userId) async {
    if ((await removals(userId)).isNotEmpty) return true;
    final row =
        await (select(sharedPhotos)
              ..where((s) => s.userId.equals(userId) & s.uploadedAt.isNull())
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }

  /// Marks [id] uploaded [at].
  Future<void> markUploaded(String id, DateTime at) =>
      (update(sharedPhotos)..where((s) => s.id.equals(id))).write(
        SharedPhotosCompanion(uploadedAt: Value(at.toUtc())),
      );

  /// Drops [id] from the outbox (its check-in or photo is gone).
  Future<void> remove(String id) =>
      (delete(sharedPhotos)..where((s) => s.id.equals(id))).go();

  /// What [userId] shared on [date], uploaded or still waiting, live.
  Stream<List<SharedPhotoRow>> watchDay(String userId, LocalDate date) =>
      (select(sharedPhotos)
            ..where((s) => s.userId.equals(userId) & s.date.equals(date.iso)))
          .watch();

  /// Takes back what [userId] shared for [habitId] on [date], or on every
  /// day without one: a photo still waiting won't go up, and sync removes
  /// what is on the server. Returns whether any of it had been uploaded
  /// from this phone.
  Future<bool> stopSharing({
    required String userId,
    required String habitId,
    LocalDate? date,
    DateTime? now,
  }) => transaction(() async {
    final dropped =
        await (delete(sharedPhotos)..where(
              (s) =>
                  s.habitId.equals(habitId) &
                  (date == null
                      ? const Constant(true)
                      : s.date.equals(date.iso)),
            ))
            .goAndReturn();
    await into(photoRemovals).insertOnConflictUpdate(
      PhotoRemovalsCompanion.insert(
        userId: userId,
        habitId: habitId,
        date: date?.iso ?? '',
        createdAt: (now ?? DateTime.now()).toUtc(),
      ),
    );
    return dropped.any((s) => s.uploadedAt != null);
  });

  /// [userId]'s photos waiting to be taken off the server, oldest first.
  Future<List<PhotoRemovalRow>> removals(String userId) =>
      (select(photoRemovals)
            ..where((r) => r.userId.equals(userId))
            ..orderBy([(r) => OrderingTerm.asc(r.createdAt)]))
          .get();

  /// [removal] is done. One asked for again meanwhile stays queued.
  Future<void> markRemoved(PhotoRemovalRow removal) =>
      (delete(photoRemovals)..where(
            (r) =>
                r.habitId.equals(removal.habitId) &
                r.date.equals(removal.date) &
                r.createdAt.equals(removal.createdAt),
          ))
          .go();
}
