import 'dart:async';
import 'dart:io';

import 'package:bakas/core/utils/ids.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Where a check-in photo comes from.
enum PhotoSource { camera, gallery }

/// Low-data mode (PROJECT_PLAN.md §6.3): longest side ~1600 px, JPEG ~70 %.
const double maxPhotoSide = 1600;
const int photoQuality = 70;

/// Folder for check-in photos inside the app's private documents folder.
const String photoFolder = 'photos';

/// Picks an image and returns its (already resized) file path, or null if
/// the user cancelled. A function so tests can swap it out.
typedef PhotoPicker = Future<String?> Function(PhotoSource source);

/// The user said no to the camera (iOS keeps that answer until they change
/// it in Settings). Choosing from the photo library never needs
/// permission: the system picker only shares the photo that was picked.
class CameraAccessDenied implements Exception {
  const CameraAccessDenied();
}

/// [PhotoPicker] backed by the phone's own camera and photo library.
///
/// Throws [CameraAccessDenied] when camera access was refused.
Future<String?> systemPhotoPicker(PhotoSource source) async {
  final XFile? file;
  try {
    file = await _pick(source);
  } on PlatformException catch (e) {
    if (e.code == 'camera_access_denied') throw const CameraAccessDenied();
    rethrow;
  }
  return file?.path;
}

Future<XFile?> _pick(PhotoSource source) => ImagePicker().pickImage(
  source: source == PhotoSource.camera
      ? ImageSource.camera
      : ImageSource.gallery,
  maxWidth: maxPhotoSide,
  maxHeight: maxPhotoSide,
  imageQuality: photoQuality,
  requestFullMetadata: false,
);

/// The file for a stored relative photo [path] under [root].
File resolvePhoto(Directory root, String path) => File('${root.path}/$path');

/// Keeps check-in photos private on the device (§5.1: photos are only
/// shared if the user chooses to post them).
///
/// Paths are stored **relative** to the documents folder
/// (`photos/<uuid>.jpg`): iOS changes the app's absolute folder between
/// updates, so absolute paths would break.
class PhotoStore {
  PhotoStore({required this.picker, required this.root});

  final PhotoPicker picker;

  /// The app's private documents folder.
  final Directory root;

  /// Picks a photo, keeps a private copy and returns its relative path, or
  /// null if the user cancelled.
  Future<String?> add(PhotoSource source) async {
    final picked = await picker(source);
    if (picked == null) return null;
    return keep(picked);
  }

  /// Keeps a private copy of the already-resized photo at [picked] and
  /// returns its relative path.
  Future<String> keep(String picked) async {
    final relative = '$photoFolder/${newId()}.jpg';
    final target = resolve(relative);
    await target.parent.create(recursive: true);
    await File(picked).copy(target.path);
    return relative;
  }

  /// The file for a stored relative [path].
  File resolve(String path) => resolvePhoto(root, path);

  /// Deletes a stored photo, if it's still there.
  Future<void> remove(String path) async {
    final file = resolve(path);
    if (file.existsSync()) await file.delete();
  }
}

/// The app's private documents folder (resolved once).
final FutureProvider<Directory> documentsDirectoryProvider =
    FutureProvider<Directory>((ref) => getApplicationDocumentsDirectory());

/// The photo picker. Overridden in tests.
final Provider<PhotoPicker> photoPickerProvider = Provider<PhotoPicker>(
  (ref) => systemPhotoPicker,
);

/// The photo store, once the documents folder is known.
final FutureProvider<PhotoStore> photoStoreProvider =
    FutureProvider<PhotoStore>(
      (ref) async => PhotoStore(
        picker: ref.watch(photoPickerProvider),
        root: await ref.watch(documentsDirectoryProvider.future),
      ),
    );
