import 'dart:async';
import 'dart:io';

import 'package:bakas/core/media/voice_note.dart';
import 'package:bakas/core/media/voice_player.dart';
import 'package:bakas/core/media/voice_recorder.dart';
import 'package:bakas/core/media/voice_store.dart';

/// A stored 12-second voice note at [path].
VoiceNote testVoiceNote(String path) => VoiceNote(
  path: path,
  length: const Duration(seconds: 12),
  levels: List.generate(voiceBarCount, (i) => i % 10),
);

/// The phone's microphone, speaker and voice files in tests: nothing real is
/// recorded, played or written.
class FakeVoice {
  /// What the user answers to the microphone prompt.
  bool allowed = true;

  /// The microphone can't start.
  bool startFails = false;

  /// What happened, in order: `ask`, `start`, `stop`, `cancel`.
  final List<String> recorder = [];

  /// What the player did, in order: `open <path>`, `play`, `pause`.
  final List<String> player = [];

  final StreamController<double> levels = StreamController.broadcast();
  final StreamController<void> interruptions = StreamController.broadcast();
  final StreamController<Duration> position = StreamController.broadcast();
  final StreamController<void> finished = StreamController.broadcast();

  late final FakeVoiceStore store = FakeVoiceStore();

  VoiceRecorder toRecorder() => _FakeRecorder(this);
  VoicePlayer toPlayer() => _FakePlayer(this);
}

class _FakeRecorder implements VoiceRecorder {
  _FakeRecorder(this.voice);

  final FakeVoice voice;

  @override
  Future<bool> askPermission() async {
    voice.recorder.add('ask');
    return voice.allowed;
  }

  @override
  Future<void> start(String path) async {
    if (voice.startFails) throw StateError('no microphone');
    voice.recorder.add('start');
  }

  @override
  Stream<double> get levels => voice.levels.stream;

  @override
  Stream<void> get interruptions => voice.interruptions.stream;

  @override
  Future<void> stop() async => voice.recorder.add('stop');

  @override
  Future<void> cancel() async => voice.recorder.add('cancel');

  @override
  Future<void> dispose() async {}
}

class _FakePlayer implements VoicePlayer {
  _FakePlayer(this.voice);

  final FakeVoice voice;

  @override
  Future<void> open(String file) async =>
      voice.player.add('open ${file.split('/').last}');

  @override
  void play() => voice.player.add('play');

  @override
  Future<void> pause() async => voice.player.add('pause');

  @override
  Stream<Duration> get position => voice.position.stream;

  @override
  Stream<void> get finished => voice.finished.stream;

  @override
  Future<void> dispose() async {}
}

class FakeVoiceStore extends VoiceStore {
  FakeVoiceStore()
    : super(root: Directory('/nonexistent'), temp: Directory('/nonexistent'));

  final List<String> discarded = [];
  final List<String> removed = [];
  int _recordings = 0;
  int _kept = 0;

  @override
  String newRecordingPath() => 'temp-${_recordings++}';

  @override
  Future<String> keep(String recorded) async => 'voice/test-${_kept++}.m4a';

  @override
  Future<void> discard(String recorded) async => discarded.add(recorded);

  @override
  Future<void> remove(String path) async => removed.add(path);
}
