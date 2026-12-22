import 'dart:io';

import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/core/media/voice_note.dart';
import 'package:bakas/core/media/voice_player.dart';
import 'package:bakas/core/media/voice_recorder.dart';
import 'package:bakas/core/media/voice_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_voice.dart';

void main() {
  group('waveform', () {
    test('keeps the loudest sample of each part', () {
      expect(waveform([0, 1, 0.5, 0], bars: 2), [9, 5]);
    });

    test('stretches short recordings and handles none', () {
      expect(waveform([1, 0], bars: 4), [9, 9, 0, 0]);
      expect(waveform([], bars: 3), [0, 0, 0]);
      expect(waveform(List.filled(600, 0.3)), hasLength(voiceBarCount));
    });
  });

  test('lengths read as minutes and seconds', () {
    expect(formatVoiceLength(const Duration(milliseconds: 7900)), '0:07');
    expect(formatVoiceLength(maxVoiceLength), '1:00');
  });

  test('loudness goes from silence to full', () {
    expect(levelFromDb(0), 1);
    expect(levelFromDb(-160), 0);
    expect(levelFromDb(double.negativeInfinity), 0);
    expect(levelFromDb(-22.5), closeTo(0.5, 0.001));
  });

  test('a voice note survives storing', () {
    const note = VoiceNote(
      path: 'voice/a.m4a',
      length: Duration(milliseconds: 12300),
      levels: [0, 4, 9],
    );
    final read = VoiceNote.fromStored(
      path: note.path,
      ms: note.length.inMilliseconds,
      levels: note.storedLevels,
    )!;
    expect(read.path, note.path);
    expect(read.length, note.length);
    expect(read.levels, note.levels);
    expect(VoiceNote.fromStored(path: null, ms: 1, levels: '1'), isNull);
  });

  test('the store moves a saved recording into voice/', () async {
    final dir = Directory.systemTemp.createTempSync('bakas_voice');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = VoiceStore(root: dir, temp: dir);
    final recorded = store.newRecordingPath();
    File(recorded).writeAsBytesSync([1, 2]);

    final path = await store.keep(recorded);

    expect(path, matches(RegExp(r'^voice/[0-9a-f-]{36}\.m4a$')));
    expect(store.resolve(path).readAsBytesSync(), [1, 2]);
    expect(File(recorded).existsSync(), isFalse);
    await store.remove(path);
    expect(store.resolve(path).existsSync(), isFalse);
    await store.remove(path); // Already gone: fine.
  });

  group('VoiceDraft', () {
    late FakeVoiceStore store;
    late ProviderContainer container;
    late ProviderSubscription<VoiceNote?> sheet;

    setUp(() {
      store = FakeVoiceStore();
      container = ProviderContainer(
        overrides: [voiceStoreProvider.overrideWith((ref) async => store)],
      );
      addTearDown(container.dispose);
      sheet = container.listen(voiceDraftProvider, (_, _) {});
    });

    Future<void> record() => container
        .read(voiceDraftProvider.notifier)
        .keep('temp', length: const Duration(seconds: 3), levels: [1]);

    test('recording again deletes the one before', () async {
      await record();
      await record();
      expect(sheet.read()!.path, 'voice/test-1.m4a');
      expect(store.removed, ['voice/test-0.m4a']);
    });

    test('closing the sheet unsaved deletes it', () async {
      await record();
      sheet.close();
      await container.pump();
      expect(store.removed, ['voice/test-0.m4a']);
    });

    test('a saved one stays', () async {
      await record();
      container.read(voiceDraftProvider.notifier).markSaved();
      sheet.close();
      await container.pump();
      expect(store.removed, isEmpty);
    });
  });

  group('VoicePlayback', () {
    late FakeVoice voice;
    late ProviderContainer container;
    late ProviderSubscription<VoicePlaybackState> state;

    setUp(() {
      voice = FakeVoice();
      container = ProviderContainer(
        overrides: [
          voicePlayerProvider.overrideWithValue(voice.toPlayer),
          documentsDirectoryProvider.overrideWith(
            (ref) async => Directory('/docs'),
          ),
        ],
      );
      addTearDown(container.dispose);
      state = container.listen(voicePlaybackProvider, (_, _) {});
    });

    test('plays, pauses and goes on', () async {
      final playback = container.read(voicePlaybackProvider.notifier);
      await playback.toggle('voice/a.m4a');
      expect(voice.player, ['pause', 'open a.m4a', 'play']);
      voice.position.add(const Duration(seconds: 2));
      await pumpEventQueue();
      await playback.toggle('voice/a.m4a');
      expect(state.read().playing, isFalse);
      expect(state.read().position, const Duration(seconds: 2));
      await playback.toggle('voice/a.m4a');
      expect(voice.player.skip(3), ['pause', 'play']);
    });

    test('another note takes over, and the end resets', () async {
      final playback = container.read(voicePlaybackProvider.notifier);
      await playback.toggle('voice/a.m4a');
      await playback.toggle('voice/b.m4a');
      expect(state.read().path, 'voice/b.m4a');
      voice.finished.add(null);
      await pumpEventQueue();
      expect(state.read().path, isNull);
      expect(state.read().playing, isFalse);
    });
  });
}
