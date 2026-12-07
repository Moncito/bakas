import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A check-in photo stored on the device (relative [path]), cropped to fill,
/// with rounded corners. Shows the surface color until it loads or if the
/// file is gone.
class LocalPhoto extends ConsumerWidget {
  const LocalPhoto({
    required this.path,
    required this.radius,
    this.cacheWidth,
    super.key,
  });

  final String path;
  final double radius;

  /// Decode at this width (physical pixels) to save memory in lists.
  final int? cacheWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final placeholder = ColoredBox(color: context.palette.surface);
    final root = ref.watch(documentsDirectoryProvider).value;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: root == null
          ? placeholder
          : Image.file(
              resolvePhoto(root, path),
              fit: BoxFit.cover,
              cacheWidth: cacheWidth,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}
