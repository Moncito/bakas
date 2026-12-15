import 'package:drift/drift.dart';

/// The profile square's light (prototype EditProfile). Stored by name, here
/// and on the server (`users.square_light`).
enum SquareLight { amber, coral, green, blue, violet }

/// The signed-in user's own profile, kept on the phone so the You tab works
/// offline. Mirrors the editable part of the server's `users` row.
///
/// Not `SyncColumns`: the server stamps `users.updated_at` itself, so sync
/// is simpler — [pendingPush] edits go up; otherwise the server's copy wins.
@DataClassName('ProfileRow')
class Profiles extends Table {
  TextColumn get userId => text()();

  TextColumn get displayName => text().nullable()();

  /// "One line about you".
  TextColumn get bio => text().nullable()();

  TextColumn get squareLight =>
      textEnum<SquareLight>().withDefault(Constant(SquareLight.amber.name))();

  /// Settings › "Friends can see my grid": whether followers see the
  /// habits and check-in days (PROJECT_PLAN §5.1). Added in schema v9.
  BoolColumn get gridPublic => boolean().withDefault(const Constant(true))();

  /// Edited on this phone and not yet on the server.
  BoolColumn get pendingPush => boolean().withDefault(const Constant(false))();

  /// When it last changed here (UTC).
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {userId};
}
