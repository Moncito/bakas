import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/features/auth/data/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Deletes the signed-in user's account everywhere (PROJECT_PLAN §6.2):
/// the server first, then this phone, then the session.
class AccountDeletion {
  AccountDeletion({
    required this.auth,
    required this.db,
    required this.photos,
    this.analytics = const NoAnalytics(),
  });

  final AuthRepository auth;
  final Analytics analytics;
  final AppDatabase db;
  final Future<PhotoStore> Function() photos;

  /// Deletes [userId]'s account.
  ///
  /// Order matters: the server goes first, so going offline midway leaves
  /// everything as it was (it throws `NetworkFailure` and nothing changed).
  /// Then the phone's copy — habits, check-ins, private notes, moods,
  /// photos and voice notes — and last the session, which sends the app back
  /// to Welcome.
  Future<void> delete(String userId) async {
    await auth.deleteAccount();
    final paths = await db.accountDao.eraseUser(userId);
    final store = await photos();
    for (final path in paths) {
      await store.remove(path);
    }
    // Counted once the account is really gone; signing out then forgets it.
    await analytics.capture(AnalyticsEvent.accountDeleted);
    await auth.signOut();
  }
}

final Provider<AccountDeletion> accountDeletionProvider =
    Provider<AccountDeletion>(
      (ref) => AccountDeletion(
        auth: ref.watch(authRepositoryProvider),
        db: ref.watch(appDatabaseProvider),
        photos: () => ref.read(photoStoreProvider.future),
        analytics: ref.watch(analyticsProvider),
      ),
    );
