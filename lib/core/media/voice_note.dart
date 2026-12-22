import 'package:flutter/foundation.dart';

/// The longest a voice note can be (decided Dec 2026); recording stops by
/// itself here.
const Duration maxVoiceLength = Duration(seconds: 60);

/// Bars in a voice note's waveform (prototype VoiceRecord).
const int voiceBarCount = 32;

/// The highest [VoiceNote.levels] value.
const int maxVoiceLevel = 9;

/// A recorded voice note: where it is, how long, and its waveform.
///
/// Private like a note: kept on the phone, never synced (§5.1).
@immutable
class VoiceNote {
  const VoiceNote({
    required this.path,
    required this.length,
    required this.levels,
  });

  /// From the check-in columns, or null without a voice note.
  static VoiceNote? fromStored({
    required String? path,
    required int? ms,
    required String? levels,
  }) => path == null
      ? null
      : VoiceNote(
          path: path,
          length: Duration(milliseconds: ms ?? 0),
          levels: [
            for (final unit in (levels ?? '').codeUnits)
              (unit - 0x30).clamp(0, maxVoiceLevel),
          ],
        );

  /// Relative to the app's documents folder, like photo paths.
  final String path;
  final Duration length;

  /// How loud each part was, 0–[maxVoiceLevel], in order.
  final List<int> levels;

  /// [levels] as stored: one digit per bar.
  String get storedLevels => levels.join();
}

/// Squeezes or stretches [samples] (0–1, in order) into [bars] waveform
/// levels, keeping the loudest sample of each part.
List<int> waveform(List<double> samples, {int bars = voiceBarCount}) {
  if (samples.isEmpty) return List.filled(bars, 0);
  return [
    for (var bar = 0; bar < bars; bar++)
      () {
        final start = bar * samples.length ~/ bars;
        final end = (bar + 1) * samples.length ~/ bars;
        var loudest = samples[start];
        for (var i = start + 1; i < end; i++) {
          if (samples[i] > loudest) loudest = samples[i];
        }
        return (loudest.clamp(0, 1) * maxVoiceLevel).round();
      }(),
  ];
}

/// `0:07`.
String formatVoiceLength(Duration length) {
  final seconds = length.inSeconds;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}
