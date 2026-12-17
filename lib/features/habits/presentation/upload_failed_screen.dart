import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/sync/shared_photo_uploads.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/features/habits/presentation/habit_providers.dart';
import 'package:bakas/features/memories/data/gallery_import.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:bakas/shared/widgets/local_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:go_router/go_router.dart';

// Prototype ErrorState ("Upload failed") geometry.
const double _iconTile = 56;
const double _iconSize = 26;
const double _thumb = 44;
const double _thumbRadius = 10;
const double _gap = 18;
const double _titleGap = 14;
const double _buttonGap = 10;
const EdgeInsets _filePadding = EdgeInsets.symmetric(
  horizontal: 12,
  vertical: 10,
);

/// A queued shared photo as the Upload failed sheet shows it: its private
/// copy, its habit and its size on disk (null if the file is gone).
typedef QueuedPhoto = ({String photoPath, String habitId, int? bytes});

/// The queued shared photo with this id, or null once it's out of the outbox.
final FutureProviderFamily<QueuedPhoto?, String> queuedPhotoProvider =
    FutureProvider.autoDispose.family<QueuedPhoto?, String>((ref, id) async {
      final row = await ref.watch(appDatabaseProvider).sharedPhotosDao.byId(id);
      if (row == null) return null;
      final root = await ref.watch(documentsDirectoryProvider.future);
      final file = resolvePhoto(root, row.photoPath);
      return (
        photoPath: row.photoPath,
        habitId: row.habitId,
        bytes: file.existsSync() ? await file.length() : null,
      );
    });

/// "Your photo didn't *upload.*" — the prototype's ErrorState, a sheet
/// shown when a shared photo's upload really failed (not while low-data
/// mode waits for Wi-Fi, and not with no network at all; PROJECT_PLAN.md
/// §6.3). The check-in is safe; only the photo waits.
///
/// "Wait for Wi-Fi" closes it (over CheckInDone, [afterCheckInDone], it
/// goes on to where CheckInDone leads); "Retry now" uploads the photo now,
/// even on mobile data.
class UploadFailedScreen extends ConsumerStatefulWidget {
  const UploadFailedScreen({
    required this.sharedPhotoId,
    this.afterCheckInDone = false,
    super.key,
  });

  /// The queued photo (a `shared_photos` outbox row id).
  final String sharedPhotoId;

  /// Opened over CheckInDone.
  final bool afterCheckInDone;

  @override
  ConsumerState<UploadFailedScreen> createState() => _UploadFailedScreenState();
}

class _UploadFailedScreenState extends ConsumerState<UploadFailedScreen> {
  UploadFailure? _failure;
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    _failure = ref
        .read(sharedPhotoUploadsProvider)
        ?.failureOf(widget.sharedPhotoId);
    ref.track(AnalyticsEvent.uploadFailedShown, {
      'reason': _failure?.name ?? 'unknown',
    });
  }

  void _close() {
    if (widget.afterCheckInDone) {
      // Where CheckInDone's "Back to today" leads.
      final offerImport = ref.read(offerImportProvider).value ?? false;
      context.goNamed(
        offerImport ? AppRoute.permissions.name : AppRoute.home.name,
      );
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.goNamed(AppRoute.home.name);
    }
  }

  Future<void> _retry() async {
    final uploads = ref.read(sharedPhotoUploadsProvider);
    if (uploads == null) return;
    setState(() => _retrying = true);
    final failure = await uploads.retry(widget.sharedPhotoId);
    ref.track(AnalyticsEvent.uploadRetried, {'uploaded': failure == null});
    if (!mounted) return;
    if (failure == null) {
      unawaited(HapticFeedback.lightImpact());
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(context.l10n.uploadFailedShared)),
        );
      _close();
      return;
    }
    setState(() {
      _retrying = false;
      _failure = failure;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final photo = ref.watch(queuedPhotoProvider(widget.sharedPhotoId)).value;
    final code = _errorCode(_failure);

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: l10n.uploadFailedTitle,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: _iconTile,
                  height: _iconTile,
                  decoration: BoxDecoration(
                    color: p.accentSoft,
                    borderRadius: BorderRadius.circular(Radii.lg),
                  ),
                  child: Icon(
                    Icons.cloud_off_rounded,
                    size: _iconSize,
                    color: p.accentInk,
                  ),
                ),
                const SizedBox(width: _titleGap),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: EmphasizedText(
                      l10n.uploadFailedTitle,
                      emphasis: l10n.uploadFailedTitleEmphasis,
                      style: context.bakasText.errorTitle,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: _gap),
            Text(
              l10n.uploadFailedBody,
              style: textTheme.bodyMedium!.copyWith(color: p.inkBody),
            ),
            if (photo != null) ...[
              const SizedBox(height: _gap),
              _FileRow(photo: photo, status: _status(l10n, _failure)),
            ],
            const SizedBox(height: _gap),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: BakasButton(
                    label: l10n.uploadFailedWait,
                    variant: BakasButtonVariant.secondary,
                    size: BakasButtonSize.medium,
                    onPressed: _retrying ? null : _close,
                  ),
                ),
                const SizedBox(width: _buttonGap),
                Expanded(
                  child: BakasButton(
                    label: l10n.uploadFailedRetry,
                    size: BakasButtonSize.medium,
                    loading: _retrying,
                    onPressed: _retry,
                  ),
                ),
              ],
            ),
            if (code != null) ...[
              const SizedBox(height: _gap),
              Text(
                l10n.uploadFailedErrorCode(code).toUpperCase(),
                textAlign: TextAlign.center,
                style: textTheme.labelSmall!.mono.copyWith(color: p.inkBody),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The status line under the photo, e.g. "FAILED · WEAK SIGNAL".
String _status(AppLocalizations l10n, UploadFailure? failure) =>
    switch (failure) {
      UploadFailure.weakSignal => l10n.uploadFailedStatusWeakSignal,
      UploadFailure.noConnection => l10n.uploadFailedStatusNoConnection,
      UploadFailure.server || null => l10n.uploadFailedStatusServer,
    }.toUpperCase();

/// The footer's error code, or null when the reason isn't known.
String? _errorCode(UploadFailure? failure) => switch (failure) {
  UploadFailure.weakSignal => 'UPLOAD_TIMEOUT',
  UploadFailure.noConnection => 'NETWORK',
  UploadFailure.server => 'SERVER',
  null => null,
};

/// The photo that's waiting: its thumbnail, habit, size and status.
class _FileRow extends ConsumerWidget {
  const _FileRow({required this.photo, required this.status});

  final QueuedPhoto photo;
  final String status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final habit = ref.watch(habitProvider(photo.habitId)).value;
    final bytes = photo.bytes;
    final name = habit?.name ?? '';
    final title = bytes == null
        ? name
        : l10n.uploadFailedFile(name, (bytes / 1e6).toStringAsFixed(1));
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.surfaceRaised,
          border: Border.all(color: p.border),
          borderRadius: BorderRadius.circular(Radii.lg),
        ),
        child: Padding(
          padding: _filePadding,
          child: Row(
            children: [
              ExcludeSemantics(
                child: SizedBox.square(
                  dimension: _thumb,
                  child: LocalPhoto(
                    path: photo.photoPath,
                    radius: _thumbRadius,
                    cacheWidth: 132,
                  ),
                ),
              ),
              const SizedBox(width: Spacing.smd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: textTheme.bodyMedium!.copyWith(
                        fontWeight: FontWeight.w500,
                        fontVariations: const [FontVariation.weight(500)],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      status,
                      style: textTheme.labelSmall!.mono.copyWith(
                        color: p.accentInk,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
