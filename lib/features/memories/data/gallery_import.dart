import 'dart:io';
import 'dart:isolate';

import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/imported_photos_dao.dart';
import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/utils/ids.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:exif/exif.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

/// Lets the user pick any number of photos from the system picker and
/// returns their (already resized) file paths; empty if they cancelled. A
/// function so tests can swap it out.
typedef MultiPhotoPicker = Future<List<String>> Function();

/// [MultiPhotoPicker] backed by the phone's own photo picker. It only
/// shares the photos picked, so it needs no gallery permission ("We never
/// scan your whole gallery"). Resizing keeps each photo's EXIF data, where
/// its capture date is.
Future<List<String>> systemMultiPhotoPicker() async {
  final files = await ImagePicker().pickMultiImage(
    maxWidth: maxPhotoSide,
    maxHeight: maxPhotoSide,
    imageQuality: photoQuality,
  );
  return [for (final file in files) file.path];
}

/// Reads when a photo was taken from its EXIF data (`DateTimeOriginal`,
/// else when it was digitized, else last edited), as local wall-clock time.
/// Null when the photo carries no date, e.g. a screenshot saved without
/// one.
Future<DateTime?> readTakenAt(List<int> bytes) async {
  final Map<String, IfdTag> tags;
  try {
    tags = await readExifFromBytes(bytes);
  } on Object {
    return null;
  }
  for (final key in const [
    'EXIF DateTimeOriginal',
    'EXIF DateTimeDigitized',
    'Image DateTime',
  ]) {
    if (parseExifDate(tags[key]?.printable) case final date?) return date;
  }
  return null;
}

/// Parses an EXIF date (`2024:03:05 18:42:10`); null if it isn't one.
@visibleForTesting
DateTime? parseExifDate(String? value) {
  final match = RegExp(
    r'^(\d{4}):(\d{2}):(\d{2})[ T](\d{2}):(\d{2}):(\d{2})',
  ).firstMatch(value?.trim() ?? '');
  if (match == null) return null;
  final [y, mo, d, h, mi, s] = [
    for (var i = 1; i <= 6; i++) int.parse(match.group(i)!),
  ];
  // Cameras with no clock set write 0000:00:00 00:00:00.
  if (y < 1900 || mo < 1 || mo > 12 || d < 1 || d > 31) return null;
  final date = DateTime(y, mo, d, h, mi, s);
  // DateTime rolls over impossible days (Feb 31); those aren't dates.
  if (date.month != mo || date.day != d) return null;
  return date;
}

/// What an import did: photos placed, on how many days, and how many were
/// left out (no date, from the future, or already imported).
typedef ImportResult = ({int photos, int days, int skipped});

/// Brings past photos in from the gallery (PROJECT_PLAN §6.1): each picked
/// photo is kept privately and placed on the day it was taken, as a
/// memory — never a check-in, so streaks stay honest.
class GalleryImport {
  GalleryImport({
    required this.db,
    required this.picker,
    required this.photoStore,
    required this.clock,
  });

  final AppDatabase db;
  final MultiPhotoPicker picker;
  final Future<PhotoStore> Function() photoStore;
  final DateTime Function() clock;

  /// Lets [userId] pick photos and imports them. Null if they picked none.
  Future<ImportResult?> run(String userId) async {
    final picked = await picker();
    if (picked.isEmpty) return null;
    // Reading EXIF is CPU work; keep it off the UI thread.
    final dates = await Isolate.run(() => _readDates(picked));
    final today = LocalDate.fromDateTime(clock());
    final dao = db.importedPhotosDao;
    final known = await dao.takenAtKeys(userId);
    final store = await photoStore();
    final drafts = <ImportedPhotoDraft>[];
    for (final (i, path) in picked.indexed) {
      final takenAt = dates[i];
      if (takenAt == null) continue;
      if (LocalDate.fromDateTime(takenAt).iso.compareTo(today.iso) > 0) {
        continue;
      }
      if (!known.add(takenAtKey(takenAt))) continue;
      drafts.add((photoPath: await store.keep(path), takenAt: takenAt));
    }
    final added = await dao.addAll(
      userId,
      drafts,
      newId: newId,
      now: clock(),
    );
    final days = {
      for (final d in drafts) LocalDate.fromDateTime(d.takenAt).iso,
    };
    return (photos: added, days: days.length, skipped: picked.length - added);
  }
}

Future<List<DateTime?>> _readDates(List<String> paths) async => [
  for (final path in paths) await readTakenAt(await File(path).readAsBytes()),
];

/// The multi-photo picker. Overridden in tests.
final Provider<MultiPhotoPicker> multiPhotoPickerProvider =
    Provider<MultiPhotoPicker>((ref) => systemMultiPhotoPicker);

final Provider<GalleryImport> galleryImportProvider = Provider<GalleryImport>(
  (ref) => GalleryImport(
    db: ref.watch(appDatabaseProvider),
    picker: ref.watch(multiPhotoPickerProvider),
    photoStore: () => ref.read(photoStoreProvider.future),
    clock: ref.watch(clockProvider),
  ),
);

/// Settings key remembering that [userId] was offered the import after a
/// check-in (ends in `.<userId>`, so deleting the account erases it).
String importOfferedKey(String userId) => 'import.offered.$userId';

/// Whether to offer the import after this check-in: signed in and not
/// offered yet. It's offered once; Settings keeps it reachable.
final StreamProvider<bool> offerImportProvider = StreamProvider<bool>((ref) {
  final user = ref.watch(signedInUserProvider);
  if (user == null) return Stream.value(false);
  return ref
      .watch(appDatabaseProvider)
      .settingsDao
      .watchValue(importOfferedKey(user.userId))
      .map((offered) => offered == null);
});

/// Remembers that the import was offered, so it isn't offered again.
Future<void> markImportOffered(WidgetRef ref) async {
  final user = ref.read(signedInUserProvider);
  if (user == null) return;
  await ref
      .read(appDatabaseProvider)
      .settingsDao
      .setValue(importOfferedKey(user.userId), 'true');
}
