import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/core/place/weather.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// Version of the export's `bakas.json`, bumped if its shape changes.
const int exportFormatVersion = 1;

/// The user's data as a .zip (PROJECT_PLAN §6.2, RA 10173 data
/// portability): `bakas.json` with their habits and check-ins — private
/// notes, moods, places and "How was today?" included, it's their copy — the
/// photos they imported from the gallery, their photos under `photos/` and
/// their voice notes under `voice/`, at the paths `bakas.json` names.
///
/// Built from this phone's database, so it works offline.
class DataExport {
  DataExport({
    required this.db,
    required this.photosRoot,
    required this.outputDir,
    required this.clock,
  });

  final AppDatabase db;

  /// Where photo and voice paths are resolved (the app's documents folder).
  final Future<Directory> Function() photosRoot;

  /// Where the zip is written (a temporary folder).
  final Future<Directory> Function() outputDir;

  final DateTime Function() clock;

  /// Writes the export for [userId] and returns the zip.
  Future<File> build({required String userId, required String username}) async {
    final data = await db.accountDao.exportUser(userId);
    final now = clock();
    final json = exportJson(
      userId: userId,
      username: username,
      exportedAt: now,
      habits: data.habits,
      checkIns: data.checkIns,
      days: data.days,
      imported: data.imported,
      shared: data.shared,
    );
    final root = await photosRoot();
    final files = <String>[
      for (final c in data.checkIns)
        if (c.photoPath case final path?)
          if (resolvePhoto(root, path).existsSync()) path,
      for (final c in data.checkIns)
        if (c.voicePath case final path?)
          if (resolvePhoto(root, path).existsSync()) path,
      for (final i in data.imported)
        if (resolvePhoto(root, i.photoPath).existsSync()) i.photoPath,
    ];
    final out = await outputDir();
    final zipPath = '${out.path}/${exportFileName(now)}';
    final rootPath = root.path;
    // Zipping files is slow; keep it off the UI thread.
    await Isolate.run(() => _writeZip(zipPath, json, rootPath, files));
    return File(zipPath);
  }
}

/// `bakas-export-2026-12-14.zip`.
String exportFileName(DateTime now) {
  String two(int n) => n.toString().padLeft(2, '0');
  return 'bakas-export-${now.year}-${two(now.month)}-${two(now.day)}.zip';
}

/// The `bakas.json` document.
String exportJson({
  required String userId,
  required String username,
  required DateTime exportedAt,
  required List<HabitRow> habits,
  required List<CheckInRow> checkIns,
  List<DayEntryRow> days = const [],
  List<ImportedPhotoRow> imported = const [],
  List<SharedPhotoRow> shared = const [],
}) {
  final habitNames = {for (final h in habits) h.id: h.name};
  final doc = {
    'app': 'Bakas',
    'format': exportFormatVersion,
    'exportedAt': exportedAt.toUtc().toIso8601String(),
    'user': {'id': userId, 'username': username},
    'habits': [
      for (final h in habits)
        {
          'id': h.id,
          'name': h.name,
          'icon': h.icon,
          'color': h.color,
          'frequency': h.frequency.name,
          'customDays': h.customDays,
          'active': h.isActive,
          'createdAt': h.createdAt.toUtc().toIso8601String(),
        },
    ],
    'checkIns': [
      for (final c in checkIns)
        {
          'id': c.id,
          'habitId': c.habitId,
          'habit': habitNames[c.habitId],
          'date': c.checkedDate,
          'note': c.note,
          'mood': c.mood?.name,
          'photo': c.photoPath,
          'voice': c.voicePath,
          'voiceSeconds': switch (c.voiceMs) {
            final ms? => ms / Duration.millisecondsPerSecond,
            null => null,
          },
          'place': switch ((c.placeLat, c.placeLng)) {
            (final latitude?, final longitude?) => {
              'name': c.placeName,
              // Rounded to about 1 km, as the app keeps it.
              'latitude': latitude,
              'longitude': longitude,
              'weather': c.weatherCode == null
                  ? null
                  : Sky.fromCode(c.weatherCode!)?.name,
              'celsius': c.weatherTemp,
            },
            _ => null,
          },
          // A streak freeze: kept the streak, wasn't a check-in.
          'frozen': c.frozen,
          'createdAt': c.createdAt.toUtc().toIso8601String(),
        },
    ],
    // "How was today?": how each day felt, with its optional line.
    'days': [
      for (final d in days)
        {'date': d.date, 'mood': d.mood.name, 'line': d.line},
    ],
    // Past photos imported from the gallery: memories, not check-ins.
    'importedPhotos': [
      for (final i in imported)
        {'date': i.date, 'takenAt': i.takenAt, 'photo': i.photoPath},
    ],
    // Check-in photos shared with followers (the photos themselves are
    // under `photos/` with their check-ins).
    'sharedPhotos': [
      for (final s in shared)
        {
          'id': s.id,
          'habitId': s.habitId,
          'habit': habitNames[s.habitId],
          'date': s.date,
          'photo': s.photoPath,
          'sharedAt': s.createdAt.toUtc().toIso8601String(),
          'uploadedAt': s.uploadedAt?.toUtc().toIso8601String(),
        },
    ],
  };
  return const JsonEncoder.withIndent('  ').convert(doc);
}

Future<void> _writeZip(
  String zipPath,
  String json,
  String rootPath,
  List<String> files,
) async {
  final encoder = ZipFileEncoder()..create(zipPath);
  final bytes = utf8.encode(json);
  encoder.addArchiveFile(ArchiveFile('bakas.json', bytes.length, bytes));
  for (final path in files) {
    await encoder.addFile(File('$rootPath/$path'), path);
  }
  await encoder.close();
}

final Provider<DataExport> dataExportProvider = Provider<DataExport>(
  (ref) => DataExport(
    db: ref.watch(appDatabaseProvider),
    photosRoot: () => ref.read(documentsDirectoryProvider.future),
    outputDir: getTemporaryDirectory,
    clock: ref.watch(clockProvider),
  ),
);
