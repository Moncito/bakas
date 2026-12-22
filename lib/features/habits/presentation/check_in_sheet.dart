import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/media/photo_store.dart';
import 'package:bakas/core/media/voice_store.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/sync/shared_photo_uploads.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/core/utils/hex_color.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/community/data/communities_providers.dart';
import 'package:bakas/features/community/data/friends_providers.dart';
import 'package:bakas/features/habits/presentation/home_providers.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/access_off_sheet.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_card.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/bakas_sheet.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:bakas/shared/widgets/local_photo.dart';
import 'package:bakas/shared/widgets/voice_note_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// "Leave today's *bakas*" — the check-in sheet from the v1 prototype.
///
/// Pick a habit, write a private line, record a private voice note, pick a
/// private mood, light up today.
/// With a photo, and a grid friends can see, the photo can be shared with
/// followers ("Share with friends", off by default), and then also with
/// communities the user joined ("Also share to"). [initialHabitId]
/// preselects a habit (route `?habit=`); otherwise the first one not done
/// today is chosen.
class CheckInSheet extends ConsumerStatefulWidget {
  const CheckInSheet({this.initialHabitId, super.key});

  final String? initialHabitId;

  @override
  ConsumerState<CheckInSheet> createState() => _CheckInSheetState();
}

class _CheckInSheetState extends ConsumerState<CheckInSheet> {
  final _note = TextEditingController();
  String? _habitId;
  Mood? _mood;
  bool _saving = false;

  /// The chosen photo's relative path in the private photo folder.
  String? _photo;

  /// "Share this photo with friends" (off until the user turns it on).
  bool _share = false;

  /// Communities picked under "Also share to", by id.
  final Set<String> _communities = {};

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  String? _defaultHabit(HomeData data) {
    final ids = data.habits.map((h) => h.habit.id);
    if (widget.initialHabitId != null && ids.contains(widget.initialHabitId)) {
      return widget.initialHabitId;
    }
    return data.habits.where((h) => !h.doneToday).firstOrNull?.habit.id ??
        data.habits.firstOrNull?.habit.id;
  }

  Future<void> _addPhoto() async {
    final l10n = context.l10n;
    final source = await showBakasSheet<PhotoSource>(
      context: context,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BakasButton(
            label: l10n.checkInTakePhoto,
            icon: Icons.photo_camera_outlined,
            onPressed: () => Navigator.pop(sheetContext, PhotoSource.camera),
          ),
          const SizedBox(height: Spacing.sm),
          BakasButton(
            label: l10n.checkInChoosePhoto,
            icon: Icons.photo_library_outlined,
            variant: BakasButtonVariant.secondary,
            onPressed: () => Navigator.pop(sheetContext, PhotoSource.gallery),
          ),
          const SizedBox(height: Spacing.smd),
          Text(
            l10n.checkInPhotoHint,
            textAlign: TextAlign.center,
            style: Theme.of(sheetContext).textTheme.labelMedium!.copyWith(
              color: sheetContext.palette.inkSecondary,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
    if (source == null || !mounted) return;
    final store = await ref.read(photoStoreProvider.future);
    final String? path;
    try {
      path = await store.add(source);
    } on CameraAccessDenied {
      if (mounted) {
        await showAccessOffSheet(
          context: context,
          title: l10n.cameraDeniedTitle,
          body: l10n.cameraDeniedBody,
        );
      }
      return;
    }
    if (path == null || !mounted) return;
    final previous = _photo;
    setState(() => _photo = path);
    if (previous != null) await store.remove(previous);
  }

  Future<void> _removePhoto() async {
    final path = _photo;
    if (path == null) return;
    setState(() {
      _photo = null;
      _share = false;
    });
    await (await ref.read(photoStoreProvider.future)).remove(path);
  }

  /// Leaving without saving: don't keep a photo nobody will see (an unsaved
  /// voice note goes by itself, see [VoiceDraft]).
  Future<void> _close() async {
    await _removePhoto();
    if (mounted) context.pop();
  }

  Future<void> _submit(HomeData data, String habitId) async {
    setState(() => _saving = true);
    final habit = data.habits.firstWhere((h) => h.habit.id == habitId).habit;
    final note = _note.text.trim();
    final db = ref.read(appDatabaseProvider);
    final date = ref.read(todayProvider);
    final photo = _photo;
    final draft = ref.read(voiceDraftProvider.notifier);
    final voice = ref.read(voiceDraftProvider);
    // Today's earlier voice note, which a new one replaces.
    final replacedVoice = voice == null
        ? null
        : await db.checkInsDao.voicePathOf(habitId, date);
    await db.checkInsDao.checkIn(
      habitId: habitId,
      userId: habit.userId,
      date: date,
      note: note.isEmpty ? null : note,
      photoPath: photo,
      voice: voice,
      mood: _mood,
    );
    draft.markSaved();
    if (replacedVoice != null) {
      await (await ref.read(voiceStoreProvider.future)).remove(replacedVoice);
    }
    ref.track(AnalyticsEvent.checkedIn, {
      'quick': false,
      'has_photo': photo != null,
      'has_voice': voice != null,
      'has_note': note.isNotEmpty,
      'has_mood': _mood != null,
    });
    // Queued, then tried right away below (low-data mode may hold it for
    // Wi-Fi); sync uploads it otherwise.
    String? sharedId;
    if (photo != null && _share && ref.read(myGridPublicProvider) == true) {
      final communities = [
        for (final c in ref.read(joinedCommunitiesProvider))
          if (_communities.contains(c.id)) c.id,
      ];
      sharedId = await db.sharedPhotosDao.share(
        userId: habit.userId,
        habitId: habitId,
        date: date,
        photoPath: photo,
        communityIds: communities,
      );
      ref.track(AnalyticsEvent.checkInShared);
      if (communities.isNotEmpty) {
        ref.track(AnalyticsEvent.checkInSharedToCommunities, {
          'count': communities.length,
        });
      }
    }
    if (!mounted) return;
    final uploads = ref.read(sharedPhotoUploadsProvider);
    // "Today is lit." (CheckInDone) replaces the sheet; it gives the haptic.
    context.goNamed(
      AppRoute.checkInDone.name,
      queryParameters: {
        'habit': habitId,
        if (_photo != null) 'photo': 'true',
        if (voice != null) 'voice': 'true',
        if (note.isNotEmpty) 'note': 'true',
        if (_mood case final mood?) 'mood': mood.name,
      },
    );
    // In the background, after CheckInDone is up: a real failure opens
    // "Upload failed" over it.
    if (sharedId != null) unawaited(uploads?.afterCheckIn(sharedId));
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(homeDataProvider).value;
    if (data == null) return const SizedBox(height: 240);

    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final label = textTheme.labelLarge!.copyWith(
      fontWeight: FontWeight.w600,
      fontVariations: const [FontVariation.weight(600)],
      letterSpacing: 0,
    );
    final habitId = _habitId ?? _defaultHabit(data);
    final now = ref.watch(clockProvider)();
    final voice = ref.watch(voiceDraftProvider);
    final canShare = _photo != null && ref.watch(myGridPublicProvider) == true;
    // Online: none while they load or when offline, and the row stays away.
    final joined = ref.watch(joinedCommunitiesProvider);

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateFormat(
                        'EEE · MMM d · h:mm a',
                        l10n.localeName,
                      ).format(now).toUpperCase(),
                      style: textTheme.labelSmall!.mono.copyWith(
                        color: p.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    EmphasizedText(
                      l10n.checkInTitle,
                      emphasis: l10n.checkInTitleEmphasis,
                      style: context.bakasText.sheetTitle,
                    ),
                  ],
                ),
              ),
              BakasIconButton(
                icon: Icons.close_rounded,
                semanticLabel: l10n.checkInClose,
                onPressed: _close,
              ),
            ],
          ),
          const SizedBox(height: Spacing.md),
          Text(l10n.checkInWhichHabit, style: label),
          const SizedBox(height: Spacing.sm),
          Wrap(
            spacing: Spacing.sm,
            runSpacing: Spacing.sm,
            children: [
              for (final item in data.habits)
                _HabitChip(
                  label: item.doneToday
                      ? l10n.checkInHabitDone(item.habit.name)
                      : item.habit.name,
                  color: colorFromHex(item.habit.color, fallback: p.accent),
                  selected: item.habit.id == habitId,
                  onTap: () => setState(() => _habitId = item.habit.id),
                ),
            ],
          ),
          const SizedBox(height: Spacing.md),
          if (_photo case final photo?)
            _ChosenPhoto(
              photo: photo,
              onChange: _addPhoto,
              onRemove: _removePhoto,
            ),
          if (canShare) ...[
            const SizedBox(height: Spacing.sm),
            _ShareRow(
              value: _share,
              onChanged: (on) {
                unawaited(HapticFeedback.selectionClick());
                setState(() => _share = on);
              },
            ),
            if (_share && joined.isNotEmpty) ...[
              const SizedBox(height: Spacing.smd),
              Text(
                l10n.checkInAlsoShareTo,
                style: textTheme.labelSmall!.mono.copyWith(
                  color: p.inkSecondary,
                ),
              ),
              const SizedBox(height: Spacing.sm),
              Wrap(
                spacing: Spacing.sm,
                runSpacing: Spacing.sm,
                children: [
                  for (final c in joined)
                    _HabitChip(
                      label: c.name,
                      color: colorFromHex(c.color, fallback: p.accent),
                      selected: _communities.contains(c.id),
                      onTap: () {
                        unawaited(HapticFeedback.selectionClick());
                        setState(() {
                          if (!_communities.remove(c.id)) {
                            _communities.add(c.id);
                          }
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: Spacing.sm),
              Text(
                l10n.checkInAlsoShareToDetail,
                style: textTheme.labelMedium!.copyWith(
                  color: p.inkBody,
                  letterSpacing: 0,
                ),
              ),
            ],
          ],
          if (_photo != null && voice != null)
            const SizedBox(height: Spacing.sm),
          if (voice != null)
            VoiceNotePlayer(
              note: voice,
              outlined: true,
              onRemove: ref.read(voiceDraftProvider.notifier).remove,
            ),
          if (_photo == null || voice == null) ...[
            if (_photo != null || voice != null)
              const SizedBox(height: Spacing.sm),
            Row(
              children: [
                if (_photo == null)
                  Expanded(
                    child: _AddTile(
                      icon: Icons.photo_camera_outlined,
                      label: l10n.checkInPhoto,
                      onTap: _addPhoto,
                    ),
                  ),
                if (_photo == null && voice == null)
                  const SizedBox(width: Spacing.sm),
                if (voice == null)
                  Expanded(
                    child: _AddTile(
                      icon: Icons.mic_none_rounded,
                      label: l10n.checkInVoiceNote,
                      onTap: () => unawaited(
                        context.pushNamed(AppRoute.voiceRecord.name),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: Spacing.md),
          Text(l10n.checkInNoteLabel, style: label),
          const SizedBox(height: 6),
          TextField(
            controller: _note,
            minLines: 3,
            maxLines: 5,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            style: context.bakasText.noteInput,
            decoration: InputDecoration(
              hintText: l10n.checkInNoteHint,
              hintStyle: context.bakasText.noteInput.copyWith(
                color: p.inkTertiary,
              ),
              counterText: '',
              filled: true,
              fillColor: p.surfaceRaised,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: Spacing.smd,
              ),
              enabledBorder: _border(p.border),
              focusedBorder: _border(p.ink, width: 2),
            ),
          ),
          const SizedBox(height: Spacing.md),
          Text(l10n.checkInMoodLabel, style: label),
          const SizedBox(height: Spacing.sm),
          Row(
            children: [
              for (final (i, mood) in Mood.values.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _MoodButton(
                    label: moodLabel(l10n, mood),
                    selected: mood == _mood,
                    // Tapping the chosen mood again clears it.
                    onTap: () =>
                        setState(() => _mood = mood == _mood ? null : mood),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: Spacing.md),
          Row(
            children: [
              Icon(Icons.lock_outline_rounded, size: 16, color: p.inkSecondary),
              const SizedBox(width: Spacing.sm),
              Expanded(
                child: Text(
                  l10n.checkInPrivacy,
                  style: textTheme.labelMedium!.copyWith(
                    color: p.inkSecondary,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Spacing.md),
          BakasButton(
            label: l10n.checkInSubmit,
            variant: BakasButtonVariant.accent,
            loading: _saving,
            onPressed: habitId == null ? null : () => _submit(data, habitId),
          ),
        ],
      ),
    );
  }

  static OutlineInputBorder _border(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.lg),
        borderSide: BorderSide(color: color, width: width),
      );
}

/// Height of a [_AddTile] (prototype CheckIn).
const double _tileHeight = 92;

/// "Photo" and "Voice note" tiles (prototype CheckIn).
class _AddTile extends StatelessWidget {
  const _AddTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      child: SizedBox(
        height: _tileHeight,
        child: BakasCard(
          radius: Radii.lg,
          padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
          onTap: onTap,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 22, color: context.palette.ink),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.labelMedium!.copyWith(letterSpacing: 0),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The chosen photo with a remove button; tapping it picks another.
class _ChosenPhoto extends StatelessWidget {
  const _ChosenPhoto({
    required this.photo,
    required this.onChange,
    required this.onRemove,
  });

  final String photo;
  final VoidCallback onChange;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SizedBox(
      height: _tileHeight * 2,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            button: true,
            label: l10n.checkInPhoto,
            child: GestureDetector(
              onTap: onChange,
              child: LocalPhoto(path: photo, radius: Radii.lg),
            ),
          ),
          Positioned(
            top: Spacing.sm,
            right: Spacing.sm,
            child: BakasIconButton(
              icon: Icons.close_rounded,
              semanticLabel: l10n.checkInRemovePhoto,
              onPressed: onRemove,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Share this photo with friends": the switch under the chosen photo,
/// styled like the Settings switches. One semantics node with its toggled
/// state.
class _ShareRow extends StatelessWidget {
  const _ShareRow({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.checkInShareWithFriends,
                  style: textTheme.bodyMedium!.copyWith(
                    fontWeight: FontWeight.w500,
                    fontVariations: const [FontVariation.weight(500)],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.checkInShareWithFriendsDetail,
                  style: textTheme.labelMedium!.copyWith(
                    color: p.inkBody,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: Spacing.sm),
          Switch(
            value: value,
            onChanged: onChanged,
            activeTrackColor: p.success,
            activeThumbColor: p.switchThumb,
            inactiveTrackColor: p.handle,
            inactiveThumbColor: p.switchThumb,
            trackOutlineColor: const WidgetStatePropertyAll(
              Colors.transparent,
            ),
          ),
        ],
      ),
    );
  }
}

/// The localized name of a [Mood].
String moodLabel(AppLocalizations l10n, Mood mood) => switch (mood) {
  Mood.rough => l10n.moodRough,
  Mood.meh => l10n.moodMeh,
  Mood.okay => l10n.moodOkay,
  Mood.good => l10n.moodGood,
  Mood.great => l10n.moodGreat,
};

/// A habit pill: color dot + name; ink when chosen (prototype CheckIn).
class _HabitChip extends StatelessWidget {
  const _HabitChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = StadiumBorder(
      side: selected ? BorderSide.none : BorderSide(color: p.border),
    );
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: Material(
        color: selected ? p.ink : p.surfaceRaised,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            // 44 pt: the smallest comfortable tap target.
            constraints: const BoxConstraints(minHeight: ControlSizes.touch),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: Spacing.sm),
                  Flexible(
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.labelLarge!.copyWith(
                        letterSpacing: 0,
                        color: selected ? p.background : p.inkSecondary,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        fontVariations: [
                          FontVariation.weight(selected ? 600 : 400),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One of the five mood buttons; glow2 amber when chosen (prototype CheckIn).
class _MoodButton extends StatelessWidget {
  const _MoodButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: selected ? BorderSide.none : BorderSide(color: p.border),
    );
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: Material(
        color: selected ? p.glow2 : p.surfaceRaised,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: ControlSizes.touch,
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium!.copyWith(
                  letterSpacing: 0,
                  // Dark text on the amber glow in both themes.
                  color: selected ? p.onAccent : p.inkSecondary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  fontVariations: [FontVariation.weight(selected ? 700 : 400)],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
