import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/tables/check_ins.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/ambient_mode.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/system_bars.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/features/habits/presentation/check_in_sheet.dart';
import 'package:bakas/features/nightly/data/nightly_providers.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/bakas_text_field.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// The dot color of a [Mood] (prototype Night).
Color moodColor(Mood mood) => switch (mood) {
  Mood.rough => MoodColors.rough,
  Mood.meh => MoodColors.meh,
  Mood.okay => MoodColors.okay,
  Mood.good => MoodColors.good,
  Mood.great => MoodColors.great,
};

/// "How was today?" (prototype Night): at night, one tap for how the day
/// felt and an optional line. Saved as a private day entry; it doesn't
/// light the grid. Shown once a night, so opening it counts as asked.
class NightScreen extends ConsumerStatefulWidget {
  const NightScreen({super.key});

  @override
  ConsumerState<NightScreen> createState() => _NightScreenState();
}

class _NightScreenState extends ConsumerState<NightScreen> {
  final _line = TextEditingController();
  Mood? _mood;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    unawaited(markAskedTonight(ref));
  }

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  void _close() =>
      context.canPop() ? context.pop() : context.goNamed(AppRoute.home.name);

  Future<void> _save(Mood mood) async {
    setState(() => _saving = true);
    unawaited(HapticFeedback.mediumImpact());
    await saveTonight(ref, mood: mood, line: _line.text);
    ref.track(AnalyticsEvent.nightAnswered, {
      'has_line': _line.text.trim().isNotEmpty,
    });
    if (mounted) _close();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.night,
      child: Builder(
        builder: (context) {
          final l10n = context.l10n;
          final p = context.palette;
          final textTheme = Theme.of(context).textTheme;
          final now = ref.watch(clockProvider)();
          return SystemBars(
            child: Scaffold(
              backgroundColor: p.background,
              body: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Spacing.lg,
                        Spacing.md,
                        Spacing.lg,
                        0,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              DateFormat(
                                'EEE · MMM d · h:mm a',
                                l10n.localeName,
                              ).format(now).toUpperCase(),
                              style: textTheme.labelMedium!.mono.copyWith(
                                color: p.inkSecondary,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.nightlight_outlined,
                            size: 20,
                            color: p.inkSecondary,
                            semanticLabel: l10n.nightModeIcon,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(28, 40, 28, 20),
                        children: [
                          Semantics(
                            header: true,
                            child: EmphasizedText(
                              l10n.nightTitle,
                              emphasis: l10n.nightTitleEmphasis,
                              style: context.bakasText.nightTitle,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            l10n.nightBody,
                            style: textTheme.bodyMedium!.copyWith(
                              color: p.inkSecondary,
                            ),
                          ),
                          const SizedBox(height: 28),
                          for (final mood in Mood.values) ...[
                            _MoodRow(
                              mood: mood,
                              label: moodLabel(l10n, mood),
                              selected: mood == _mood,
                              onTap: () {
                                unawaited(HapticFeedback.selectionClick());
                                setState(() => _mood = mood);
                              },
                            ),
                            const SizedBox(height: Spacing.sm),
                          ],
                          const SizedBox(height: 20),
                          Text(
                            l10n.nightLineLabel,
                            style: textTheme.labelLarge!.copyWith(
                              color: p.inkSecondary,
                              letterSpacing: 0,
                            ),
                          ),
                          const SizedBox(height: 6),
                          BakasTextField(
                            controller: _line,
                            hint: l10n.nightLineHint,
                            style: context.bakasText.noteInput,
                            textCapitalization: TextCapitalization.sentences,
                            maxLength: 140,
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Spacing.mlg,
                        0,
                        Spacing.mlg,
                        Spacing.md,
                      ),
                      child: Column(
                        children: [
                          BakasButton(
                            label: l10n.nightSave,
                            variant: BakasButtonVariant.accent,
                            loading: _saving,
                            onPressed: switch (_mood) {
                              final mood? => () => _save(mood),
                              null => null,
                            },
                          ),
                          const SizedBox(height: Spacing.sm),
                          BakasButton(
                            label: l10n.nightSkip,
                            variant: BakasButtonVariant.text,
                            onPressed: _saving ? null : _close,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One mood: a colored dot and its name; outlined in amber when chosen.
class _MoodRow extends StatelessWidget {
  const _MoodRow({
    required this.mood,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Mood mood;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = moodColor(mood);
    return Semantics(
      button: true,
      selected: selected,
      container: true,
      child: Material(
        color: selected ? MoodColors.selectedBackground : p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
          side: BorderSide(color: selected ? MoodColors.good : p.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: ControlSizes.medium,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
              child: Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      boxShadow: selected
                          ? const [
                              BoxShadow(
                                color: MoodColors.glow,
                                blurRadius: 10,
                                spreadRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                    child: const SizedBox.square(dimension: 12),
                  ),
                  const SizedBox(width: 14),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      fontVariations: [
                        FontVariation.weight(selected ? 600 : 400),
                      ],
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
