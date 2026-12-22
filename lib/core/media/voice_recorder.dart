import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';

/// The quietest sound the waveform shows, in dBFS; below it a bar is flat.
const double _silenceDb = -45;

/// How often loudness is measured while recording.
const Duration voiceLevelInterval = Duration(milliseconds: 100);

/// Records from the microphone to a file. An interface so tests never touch
/// the real one.
abstract interface class VoiceRecorder {
  /// Whether the microphone may be used, asking the user if they haven't
  /// answered yet.
  Future<bool> askPermission();

  /// Starts recording to [path].
  Future<void> start(String path);

  /// How loud it is, 0–1, every [voiceLevelInterval] while recording.
  Stream<double> get levels;

  /// The phone took the microphone away (a call): recording is on hold.
  Stream<void> get interruptions;

  /// Finishes the file.
  Future<void> stop();

  /// Stops and throws the recording away.
  Future<void> cancel();

  Future<void> dispose();
}

/// 0–1 loudness from [db], in dBFS (0 is the loudest).
double levelFromDb(double db) =>
    db.isFinite ? (1 - db / _silenceDb).clamp(0, 1).toDouble() : 0;

/// [VoiceRecorder] on the phone's own microphone: mono AAC at 64 kbps, about
/// half a megabyte a minute.
class DeviceVoiceRecorder implements VoiceRecorder {
  final AudioRecorder _recorder = AudioRecorder();

  @override
  Future<bool> askPermission() => _recorder.hasPermission();

  @override
  Future<void> start(String path) => _recorder.start(
    const RecordConfig(bitRate: 64000, numChannels: 1),
    path: path,
  );

  @override
  Stream<double> get levels => _recorder
      .onAmplitudeChanged(voiceLevelInterval)
      .map((amplitude) => levelFromDb(amplitude.current));

  @override
  Stream<void> get interruptions =>
      _recorder.onStateChanged().where((state) => state == RecordState.pause);

  @override
  Future<void> stop() => _recorder.stop();

  @override
  Future<void> cancel() => _recorder.cancel();

  @override
  Future<void> dispose() => _recorder.dispose();
}

/// Makes a recorder for one visit to the recording screen. Overridden in
/// tests.
final Provider<VoiceRecorder Function()> voiceRecorderProvider =
    Provider<VoiceRecorder Function()>((ref) => DeviceVoiceRecorder.new);
