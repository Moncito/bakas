import 'dart:async';
import 'dart:io';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/auth/presentation/auth_messages.dart';
import 'package:bakas/features/profile/data/data_export.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Hands a file to the system share sheet (save to Files, AirDrop, Drive…).
typedef ShareFile = Future<void> Function(File file, {Rect? origin});

/// The share sheet. Overridden in tests.
final Provider<ShareFile> shareFileProvider = Provider<ShareFile>(
  (ref) =>
      (file, {origin}) => SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/zip')],
          sharePositionOrigin: origin,
        ),
      ),
);

/// Builds the export and opens the share sheet for it; shows a short error
/// under [builder]'s widget if that fails. Used by Settings ("Export my
/// data") and Delete account ("Export my data first").
class ExportData extends ConsumerStatefulWidget {
  const ExportData({required this.builder, super.key});

  /// Draws the control; its `onTap` is null while the export is made.
  final Widget Function(
    BuildContext context, {
    required bool busy,
    required VoidCallback? onTap,
  })
  builder;

  @override
  ConsumerState<ExportData> createState() => _ExportDataState();
}

class _ExportDataState extends ConsumerState<ExportData> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _export() async {
    final user = ref.read(signedInUserProvider);
    if (user == null) return;
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    setState(() {
      _busy = true;
      _failed = false;
    });
    unawaited(HapticFeedback.lightImpact());
    try {
      final zip = await ref
          .read(dataExportProvider)
          .build(userId: user.userId, username: user.username);
      await ref.read(shareFileProvider)(zip, origin: origin);
      ref.track(AnalyticsEvent.dataExported);
    } on Object {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      widget.builder(context, busy: _busy, onTap: _busy ? null : _export),
      if (_failed)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: AuthErrorText(context.l10n.exportFailed),
        ),
    ],
  );
}
