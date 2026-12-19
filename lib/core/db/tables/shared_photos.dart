import 'package:drift/drift.dart';

/// Check-in photos the user chose to share with their followers (the
/// "Share with friends" switch on the check-in sheet; PROJECT_PLAN §5.1),
/// waiting to be uploaded — an outbox, device-only, so no `SyncColumns`.
///
/// Sync uploads the photo to the `shared-photos` bucket and inserts the
/// server `posts` row once the check-in itself is on the server, then
/// stamps [uploadedAt]. One row per habit per day, like check-ins: sharing
/// that day again replaces the photo and queues it again.
@DataClassName('SharedPhotoRow')
class SharedPhotos extends Table {
  /// Client UUID; also the server post's id.
  TextColumn get id => text()();

  TextColumn get userId => text()();

  TextColumn get habitId => text()();

  /// The check-in's local calendar day, `yyyy-MM-dd` (a `LocalDate`).
  TextColumn get date => text()();

  /// The check-in photo's path, relative to the documents folder.
  TextColumn get photoPath => text()();

  /// When the user shared it (UTC).
  DateTimeColumn get createdAt => dateTime()();

  /// The communities it also goes to, by server id, comma-separated; empty
  /// for followers only (see [communityIdsOf]).
  TextColumn get communityIds => text().withDefault(const Constant(''))();

  /// When sync uploaded it (UTC); null while it waits.
  DateTimeColumn get uploadedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {habitId, date},
  ];
}

/// [SharedPhotos.communityIds] as a list.
List<String> communityIdsOf(String stored) =>
    stored.isEmpty ? const [] : stored.split(',');

/// A list of community ids as [SharedPhotos.communityIds] stores them.
String storeCommunityIds(Iterable<String> ids) => ids.join(',');
