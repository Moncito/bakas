import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/local_date.dart';
import 'package:bakas/features/profile/data/data_export.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../core/db/test_database.dart';
import '../../../helpers/fake_place.dart';
import '../../../helpers/fake_voice.dart';

void main() {
  late AppDatabase db;
  late Directory photos;
  late Directory out;
  late DataExport export;

  setUp(() {
    db = openTestDatabase();
    photos = Directory.systemTemp.createTempSync('bakas_photos');
    out = Directory.systemTemp.createTempSync('bakas_out');
    addTearDown(() {
      photos.deleteSync(recursive: true);
      out.deleteSync(recursive: true);
    });
    export = DataExport(
      db: db,
      photosRoot: () async => photos,
      outputDir: () async => out,
      clock: () => DateTime(2026, 12, 14, 9),
    );
  });

  test('names the file after the day', () {
    expect(
      exportFileName(DateTime(2026, 3, 7)),
      'bakas-export-2026-03-07.zip',
    );
  });

  test('zips bakas.json and the photos it names', () async {
    final habit = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Morning run',
      icon: 'move',
      color: HabitColor.coral.hex,
    );
    File('${photos.path}/photos/a.jpg')
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    File('${photos.path}/voice/a.m4a')
      ..createSync(recursive: true)
      ..writeAsBytesSync([7, 8]);
    await db.checkInsDao.checkIn(
      habitId: habit,
      userId: 'u1',
      date: LocalDate.parse('2026-12-01'),
      note: 'First 5K',
      photoPath: 'photos/a.jpg',
      voice: testVoiceNote('voice/a.m4a'),
      mood: Mood.great,
      place: testPlace,
    );
    // A photo whose file is gone is listed but not zipped.
    await db.checkInsDao.checkIn(
      habitId: habit,
      userId: 'u1',
      date: LocalDate.parse('2026-12-02'),
      photoPath: 'photos/missing.jpg',
    );

    await db.dayEntriesDao.saveEntry(
      userId: 'u1',
      date: LocalDate.parse('2026-12-01'),
      mood: Mood.good,
      line: 'Long shift.',
    );

    final zip = await export.build(userId: 'u1', username: 'sainty');

    expect(zip.path, endsWith('bakas-export-2026-12-14.zip'));
    final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
    expect(
      archive.files.map((f) => f.name),
      unorderedEquals(['bakas.json', 'photos/a.jpg', 'voice/a.m4a']),
    );
    expect(archive.findFile('photos/a.jpg')!.content, [1, 2, 3]);

    final json =
        jsonDecode(utf8.decode(archive.findFile('bakas.json')!.content))
            as Map<String, dynamic>;
    expect(json['app'], 'Bakas');
    expect(json['format'], exportFormatVersion);
    expect(json['user'], {'id': 'u1', 'username': 'sainty'});
    final habits = json['habits'] as List<dynamic>;
    expect((habits.single as Map)['name'], 'Morning run');
    final checkIns = json['checkIns'] as List<dynamic>;
    expect(checkIns, hasLength(2));
    final first = checkIns.first as Map<String, dynamic>;
    expect(first['date'], '2026-12-01');
    expect(first['habit'], 'Morning run');
    expect(first['note'], 'First 5K');
    expect(first['mood'], 'great');
    expect(first['photo'], 'photos/a.jpg');
    expect(first['voice'], 'voice/a.m4a');
    expect(first['voiceSeconds'], 12);
    expect((checkIns.last as Map)['voice'], isNull);
    expect(first['place'], {
      'name': 'Sampaloc',
      'latitude': 14.61,
      'longitude': 121.0,
      'weather': null,
      'celsius': null,
    });
    expect((checkIns.last as Map)['place'], isNull);
    expect(json['days'], [
      {'date': '2026-12-01', 'mood': 'good', 'line': 'Long shift.'},
    ]);
  });

  test('includes photos imported from the gallery', () async {
    File('${photos.path}/photos/old.jpg')
      ..createSync(recursive: true)
      ..writeAsBytesSync([4, 5]);
    await db.importedPhotosDao.addAll(
      'u1',
      [(photoPath: 'photos/old.jpg', takenAt: DateTime(2024, 3, 5, 18, 42))],
      newId: () => 'i1',
    );

    final zip = await export.build(userId: 'u1', username: 'sainty');

    final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
    expect(archive.findFile('photos/old.jpg')!.content, [4, 5]);
    final json =
        jsonDecode(utf8.decode(archive.findFile('bakas.json')!.content))
            as Map<String, dynamic>;
    expect(json['importedPhotos'], [
      {
        'date': '2024-03-05',
        'takenAt': '2024-03-05T18:42:00',
        'photo': 'photos/old.jpg',
      },
    ]);
    expect(json['checkIns'], isEmpty);
  });

  test('lists the photos shared with friends, metadata only', () async {
    final habit = await db.habitsDao.createHabit(
      userId: 'u1',
      name: 'Morning run',
      icon: 'move',
      color: HabitColor.coral.hex,
    );
    File('${photos.path}/photos/a.jpg')
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    await db.checkInsDao.checkIn(
      habitId: habit,
      userId: 'u1',
      date: LocalDate.parse('2026-12-01'),
      photoPath: 'photos/a.jpg',
    );
    await db.sharedPhotosDao.share(
      userId: 'u1',
      habitId: habit,
      date: LocalDate.parse('2026-12-01'),
      photoPath: 'photos/a.jpg',
      id: () => 's1',
      now: DateTime.utc(2026, 12, 1, 8),
    );
    await db.sharedPhotosDao.markUploaded('s1', DateTime.utc(2026, 12, 1, 9));

    final zip = await export.build(userId: 'u1', username: 'sainty');

    final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
    // The photo is zipped once, with its check-in.
    expect(
      archive.files.map((f) => f.name),
      unorderedEquals(['bakas.json', 'photos/a.jpg']),
    );
    final json =
        jsonDecode(utf8.decode(archive.findFile('bakas.json')!.content))
            as Map<String, dynamic>;
    expect(json['sharedPhotos'], [
      {
        'id': 's1',
        'habitId': habit,
        'habit': 'Morning run',
        'date': '2026-12-01',
        'photo': 'photos/a.jpg',
        'sharedAt': '2026-12-01T08:00:00.000Z',
        'uploadedAt': '2026-12-01T09:00:00.000Z',
      },
    ]);
  });

  test('an account with nothing yet still exports', () async {
    final zip = await export.build(userId: 'u1', username: 'sainty');

    final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
    final json =
        jsonDecode(utf8.decode(archive.findFile('bakas.json')!.content))
            as Map<String, dynamic>;
    expect(json['habits'], isEmpty);
    expect(json['checkIns'], isEmpty);
    expect(json['sharedPhotos'], isEmpty);
  });
}
