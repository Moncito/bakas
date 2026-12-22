import 'dart:async';

import 'package:bakas/core/media/photo_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

/// Plays audio files. An interface so tests never touch the real one.
abstract interface class VoicePlayer {
  /// Opens [file], ready to [play] from its start.
  Future<void> open(String file);

  /// Plays, or goes on after [pause].
  void play();

  Future<void> pause();

  Stream<Duration> get position;

  /// The file played to its end.
  Stream<void> get finished;

  Future<void> dispose();
}

/// [VoicePlayer] on the phone's speaker. Plays with the silent switch on,
/// like other media.
class DeviceVoicePlayer implements VoicePlayer {
  final AudioPlayer _player = AudioPlayer();

  @override
  Future<void> open(String file) => _player.setFilePath(file);

  // Completes only when playback ends, so nothing waits for it.
  @override
  void play() => unawaited(_player.play());

  @override
  Future<void> pause() => _player.pause();

  @override
  Stream<Duration> get position => _player.positionStream;

  @override
  Stream<void> get finished => _player.processingStateStream.where(
    (state) => state == ProcessingState.completed,
  );

  @override
  Future<void> dispose() => _player.dispose();
}

/// Makes the player. Overridden in tests.
final Provider<VoicePlayer Function()> voicePlayerProvider =
    Provider<VoicePlayer Function()>((ref) => DeviceVoicePlayer.new);

/// What's playing: the voice note at [path], how far in, and whether it's
/// going or paused. [path] is null when nothing is.
@immutable
class VoicePlaybackState {
  const VoicePlaybackState({
    this.path,
    this.position = Duration.zero,
    this.playing = false,
  });

  final String? path;
  final Duration position;
  final bool playing;

  VoicePlaybackState copyWith({Duration? position, bool? playing}) =>
      VoicePlaybackState(
        path: path,
        position: position ?? this.position,
        playing: playing ?? this.playing,
      );
}

/// Plays one voice note at a time, and stops when no screen shows one.
class VoicePlayback extends Notifier<VoicePlaybackState> {
  VoicePlayer? _player;
  final List<StreamSubscription<void>> _subscriptions = [];

  @override
  VoicePlaybackState build() {
    ref.onDispose(() {
      for (final subscription in _subscriptions) {
        unawaited(subscription.cancel());
      }
      unawaited(_player?.dispose());
    });
    return const VoicePlaybackState();
  }

  /// Plays the voice note at the relative [path], or pauses it if it's the
  /// one playing.
  Future<void> toggle(String path) async {
    final player = _player ??= _makePlayer();
    if (state.path == path) {
      if (state.playing) {
        state = state.copyWith(playing: false);
        await player.pause();
      } else {
        state = state.copyWith(playing: true);
        player.play();
      }
      return;
    }
    state = VoicePlaybackState(path: path, playing: true);
    try {
      await player.pause();
      final root = await ref.read(documentsDirectoryProvider.future);
      await player.open(resolvePhoto(root, path).path);
      // Something else was tapped, or the screen closed, while it opened.
      if (!ref.mounted || state.path != path || !state.playing) return;
      player.play();
    } on Object {
      // The file is gone or can't be read: back to not playing.
      if (ref.mounted && state.path == path) stop();
    }
  }

  /// Forgets what was playing.
  void stop() {
    state = const VoicePlaybackState();
    unawaited(_player?.pause());
  }

  VoicePlayer _makePlayer() {
    final player = ref.read(voicePlayerProvider)();
    _subscriptions
      ..add(
        player.position.listen((position) {
          if (state.playing) state = state.copyWith(position: position);
        }),
      )
      ..add(player.finished.listen((_) => stop()));
    return player;
  }
}

final NotifierProvider<VoicePlayback, VoicePlaybackState>
voicePlaybackProvider =
    NotifierProvider.autoDispose<VoicePlayback, VoicePlaybackState>(
      VoicePlayback.new,
    );
