import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/daos/imported_photos_dao.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/media/voice_note.dart';
import 'package:bakas/core/place/weather.dart';
import 'package:bakas/features/memories/domain/day_light.dart';
import 'package:flutter/foundation.dart';

/// When in the day something happened, for the Day title ("A Thursday
/// evening").
enum PartOfDay {
  /// 05:00–11:59.
  morning,

  /// 12:00–16:59.
  afternoon,

  /// 17:00–21:59.
  evening,

  /// 22:00–04:59.
  night
  ;

  /// The part of the day of a local [time].
  static PartOfDay of(DateTime time) => switch (time.hour) {
    >= 5 && < 12 => morning,
    >= 12 && < 17 => afternoon,
    >= 17 && < 22 => evening,
    _ => night,
  };
}

/// Whether friends can see a photo of a day.
enum PhotoShare {
  /// Shared, waiting to upload.
  waiting,

  /// Shared and uploaded.
  shared,
}

/// A photo left on a day, with when it was left (local time). One that is
/// shared has its [PhotoShare] and the habit it was left for.
typedef DayPhoto = ({
  String path,
  DateTime time,
  PhotoShare? share,
  String? habitId,
});

/// A note left on a day, with the habit it was left for.
typedef DayNote = ({String text, String habitName});

/// A voice note left on a day, with the habit it was left for.
typedef DayVoice = ({VoiceNote note, String habitName});

/// Where a day was and what the weather was like, from the last check-in
/// with a place. The name and the weather are null until they're looked up.
typedef DayPlace = ({
  String? name,
  double latitude,
  double longitude,
  DateTime time,
  Sky? sky,
  double? celsius,
});

/// Everything left on one day, merged across habits (prototype Day).
///
/// Several habits can be checked in on one day, each with its own photo,
/// note, voice note and mood; the Day screen shows them as one day: every
/// photo in one carousel, every note and voice note on its own card, each
/// distinct mood once. Photos imported from the gallery join the carousel,
/// in the order they were taken.
@immutable
class DayMemory {
  const DayMemory({
    required this.habits,
    required this.photos,
    required this.voices,
    required this.notes,
    required this.moods,
    required this.lastTime,
    this.place,
  });

  /// Merges a day's check-ins (oldest first, each with its habit) and the
  /// photos imported for it (oldest first). [shared] holds what was shared
  /// that day.
  factory DayMemory.from(
    List<(CheckInRow, HabitRow)> entries, {
    List<ImportedPhotoRow> imported = const [],
    List<SharedPhotoRow> shared = const [],
  }) {
    PhotoShare? shareOf(CheckInRow checkIn) {
      for (final s in shared) {
        // The same photo: one added later isn't what friends see.
        if (s.habitId == checkIn.habitId && s.photoPath == checkIn.photoPath) {
          return s.uploadedAt == null ? PhotoShare.waiting : PhotoShare.shared;
        }
      }
      return null;
    }

    final moods = <Mood>[];
    for (final (checkIn, _) in entries) {
      if (checkIn.mood case final mood? when !moods.contains(mood)) {
        moods.add(mood);
      }
    }
    return DayMemory(
      habits: [for (final (_, habit) in entries) habit],
      photos: [
        for (final (checkIn, _) in entries)
          if (checkIn.photoPath case final path?)
            (
              path: path,
              time: checkIn.createdAt.toLocal(),
              share: shareOf(checkIn),
              habitId: checkIn.habitId,
            ),
        for (final photo in imported)
          (
            path: photo.photoPath,
            time: parseTakenAt(photo.takenAt),
            share: null,
            habitId: null,
          ),
      ]..sort((a, b) => a.time.compareTo(b.time)),
      voices: [
        for (final (checkIn, habit) in entries)
          if (VoiceNote.fromStored(
                path: checkIn.voicePath,
                ms: checkIn.voiceMs,
                levels: checkIn.voiceLevels,
              )
              case final note?)
            (note: note, habitName: habit.name),
      ],
      notes: [
        for (final (checkIn, habit) in entries)
          if (checkIn.note?.trim() case final text? when text.isNotEmpty)
            (text: text, habitName: habit.name),
      ],
      moods: moods,
      place: _placeOf(entries),
      lastTime: entries.isNotEmpty
          ? entries.last.$1.createdAt.toLocal()
          : imported.isNotEmpty
          ? parseTakenAt(imported.last.takenAt)
          : null,
    );
  }

  static DayPlace? _placeOf(List<(CheckInRow, HabitRow)> entries) {
    DayPlace? last;
    for (final (c, _) in entries) {
      if ((c.placeLat, c.placeLng, c.placeAt) case (
        final latitude?,
        final longitude?,
        final at?,
      ) when last == null || at.isAfter(last.time)) {
        last = (
          name: c.placeName,
          latitude: latitude,
          longitude: longitude,
          time: at.toLocal(),
          sky: c.weatherCode == null ? null : Sky.fromCode(c.weatherCode!),
          celsius: c.weatherTemp,
        );
      }
    }
    return last;
  }

  /// The habits checked in, in check-in order.
  final List<HabitRow> habits;
  final List<DayPhoto> photos;
  final List<DayVoice> voices;
  final List<DayNote> notes;

  /// Distinct moods, in check-in order.
  final List<Mood> moods;

  /// When the last check-in was made (local) — on a day with only imported
  /// photos, when the last was taken — or null on an empty day.
  final DateTime? lastTime;

  /// Where the day was, if a place was added.
  final DayPlace? place;

  /// The sky for the title ("A rainy evening"): only when its weather is
  /// from the part of the day the title names.
  Sky? get titleSky => switch (place) {
    final place? when PartOfDay.of(place.time) == partOfDay => place.sky,
    _ => null,
  };

  /// The light the day had when its title says it was: around the real
  /// [sunset] when the place is known. Null on an empty day.
  DayLight? light({DateTime? sunset}) => switch (lastTime) {
    final time? => (sun: SunLight.at(time, sunset: sunset), sky: titleSky),
    null => null,
  };

  /// Nothing was checked in on this day and no photo imported for it.
  bool get isEmpty => habits.isEmpty && photos.isEmpty;

  /// The part of the day of [lastTime], for the title.
  PartOfDay? get partOfDay => lastTime == null ? null : PartOfDay.of(lastTime!);
}
