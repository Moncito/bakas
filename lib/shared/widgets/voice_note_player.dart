import 'dart:async';

import 'package:bakas/core/media/voice_note.dart';
import 'package:bakas/core/media/voice_player.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:bakas/shared/widgets/voice_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Waveform geometry (prototype Day).
const double _barsHeight = 28;
const double _barWidth = 3;

/// A voice note to listen to (prototype Day): play or pause, its waveform
/// filling as it plays, and how long it is — or how far in while playing.
class VoiceNotePlayer extends ConsumerWidget {
  const VoiceNotePlayer({
    required this.note,
    this.habitName,
    this.outlined = false,
    this.onRemove,
    super.key,
  });

  final VoiceNote note;

  /// The habit it was left for, for screen readers.
  final String? habitName;

  /// A raised card with a border, on the app background (check-in sheet)
  /// rather than on a memory.
  final bool outlined;

  /// Shows a remove button when set.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    final playback = ref.watch(voicePlaybackProvider);
    final open = playback.path == note.path;
    final playing = open && playback.playing;
    final total = note.length.inMilliseconds;
    final progress = open && total > 0
        ? (playback.position.inMilliseconds / total).clamp(0, 1).toDouble()
        : 0.0;
    final habit = habitName;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: outlined ? p.surfaceRaised : p.background,
        borderRadius: BorderRadius.circular(Radii.lg),
        border: outlined ? Border.all(color: p.border) : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.smd,
          vertical: 10,
        ),
        child: Row(
          children: [
            Semantics(
              container: true,
              button: true,
              label: playing
                  ? l10n.voicePause
                  : habit == null
                  ? l10n.voicePlay
                  : l10n.voicePlayFrom(habit),
              child: Material(
                color: p.ink,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    unawaited(HapticFeedback.selectionClick());
                    unawaited(
                      ref
                          .read(voicePlaybackProvider.notifier)
                          .toggle(note.path),
                    );
                  },
                  child: SizedBox.square(
                    dimension: ControlSizes.touch,
                    child: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 24,
                      color: p.background,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: Spacing.smd),
            Expanded(
              child: VoiceBars(
                levels: [
                  for (final level in note.levels) level / maxVoiceLevel,
                ],
                filled: progress,
                height: _barsHeight,
                barWidth: _barWidth,
                color: p.ink,
                dimColor: p.inkTertiary,
              ),
            ),
            const SizedBox(width: Spacing.smd),
            Text(
              formatVoiceLength(open ? playback.position : note.length),
              style: Theme.of(
                context,
              ).textTheme.labelSmall!.mono.copyWith(color: p.inkBody),
            ),
            if (onRemove case final onRemove?) ...[
              const SizedBox(width: Spacing.sm),
              BakasIconButton(
                icon: Icons.close_rounded,
                semanticLabel: l10n.checkInRemoveVoice,
                onPressed: onRemove,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
