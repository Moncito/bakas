import 'dart:async';
import 'dart:io';

import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/core/media/voice_note.dart';
import 'package:bakas/core/utils/ids.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// Folder for voice notes inside the app's private documents folder.
const String voiceFolder = 'voice';

/// Keeps voice notes private on the device (§5.1): they're never uploaded.
///
/// Recording goes to a temporary file first; only a note the user saves is
/// moved to `voice/<uuid>.m4a`, stored relative like photos.
class VoiceStore {
  VoiceStore({required this.root, required this.temp});

  /// The app's private documents folder.
  final Directory root;

  /// Where a recording goes until it's saved.
  final Directory temp;

  /// A fresh temporary file path to record to.
  String newRecordingPath() => '${temp.path}/voice-${newId()}.m4a';

  /// Moves the recording at [recorded] into the private folder and returns
  /// its relative path.
  Future<String> keep(String recorded) async {
    final relative = '$voiceFolder/${newId()}.m4a';
    final target = resolve(relative);
    await target.parent.create(recursive: true);
    await File(recorded).copy(target.path);
    await discard(recorded);
    return relative;
  }

  /// Deletes a recording that wasn't saved.
  Future<void> discard(String recorded) => _delete(File(recorded));

  /// The file for a stored relative [path].
  File resolve(String path) => File('${root.path}/$path');

  /// Deletes a stored voice note, if it's still there.
  Future<void> remove(String path) => _delete(resolve(path));

  Future<void> _delete(File file) async {
    if (file.existsSync()) await file.delete();
  }
}

/// The voice store, once the folders are known.
final FutureProvider<VoiceStore> voiceStoreProvider =
    FutureProvider<VoiceStore>(
      (ref) async => VoiceStore(
        root: await ref.watch(documentsDirectoryProvider.future),
        temp: await getTemporaryDirectory(),
      ),
    );

/// The voice note recorded for the open check-in sheet, before it's saved.
///
/// Lives as long as the sheet: closing it any way without saving deletes
/// the recording, so nothing private is left behind.
class VoiceDraft extends Notifier<VoiceNote?> {
  VoiceStore? _store;
  VoiceNote? _unsaved;

  @override
  VoiceNote? build() {
    ref.onDispose(() => unawaited(_deleteUnsaved()));
    return null;
  }

  /// Keeps the recording at [recorded] as the draft, replacing any earlier
  /// one.
  Future<void> keep(
    String recorded, {
    required Duration length,
    required List<int> levels,
  }) async {
    final store = await ref.read(voiceStoreProvider.future);
    _store = store;
    final path = await store.keep(recorded);
    if (!ref.mounted) return store.remove(path);
    await _deleteUnsaved();
    state = _unsaved = VoiceNote(path: path, length: length, levels: levels);
  }

  /// Takes the voice note off the check-in and deletes it.
  Future<void> remove() async {
    state = null;
    await _deleteUnsaved();
  }

  /// The draft was saved with a check-in: its file stays.
  void markSaved() => _unsaved = null;

  Future<void> _deleteUnsaved() async {
    final path = _unsaved?.path;
    _unsaved = null;
    if (path != null) await _store?.remove(path);
  }
}

final NotifierProvider<VoiceDraft, VoiceNote?> voiceDraftProvider =
    NotifierProvider.autoDispose<VoiceDraft, VoiceNote?>(VoiceDraft.new);
