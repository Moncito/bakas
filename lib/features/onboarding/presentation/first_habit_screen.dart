import 'dart:async';

import 'package:bakas/core/analytics/analytics.dart';
import 'package:bakas/core/db/app_database.dart';
import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/auth/data/auth_providers.dart';
import 'package:bakas/features/onboarding/domain/habit_preset.dart';
import 'package:bakas/features/onboarding/presentation/onboarding_progress.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

const double _tileHeight = 84;

/// The tile's two lines of text at normal size (name 20 + gap 2 + hint
/// 16); the rest of [_tileHeight] is the dot and padding.
const double _tileTextHeight = 38;
const double _tileRadius = 18;
const double _tileGap = 10;
const double _dotSize = 12;
const double _makeOwnHeight = 52;

/// Localized name and hint of a [HabitPreset].
extension HabitPresetL10n on HabitPreset {
  String label(AppLocalizations l10n) => switch (this) {
    HabitPreset.move => l10n.presetMove,
    HabitPreset.read => l10n.presetRead,
    HabitPreset.journal => l10n.presetJournal,
    HabitPreset.water => l10n.presetWater,
    HabitPreset.study => l10n.presetStudy,
    HabitPreset.save => l10n.presetSave,
    HabitPreset.pray => l10n.presetPray,
    HabitPreset.sleep => l10n.presetSleep,
  };

  String hint(AppLocalizations l10n) => switch (this) {
    HabitPreset.move => l10n.presetMoveHint,
    HabitPreset.read => l10n.presetReadHint,
    HabitPreset.journal => l10n.presetJournalHint,
    HabitPreset.water => l10n.presetWaterHint,
    HabitPreset.study => l10n.presetStudyHint,
    HabitPreset.save => l10n.presetSaveHint,
    HabitPreset.pray => l10n.presetPrayHint,
    HabitPreset.sleep => l10n.presetSleepHint,
  };
}

/// Onboarding step 2 — the prototype's FirstHabit: pick up to three starter
/// habits, or make your own, then go on to FirstSquare.
class FirstHabitScreen extends ConsumerStatefulWidget {
  const FirstHabitScreen({super.key});

  @override
  ConsumerState<FirstHabitScreen> createState() => _FirstHabitScreenState();
}

class _FirstHabitScreenState extends ConsumerState<FirstHabitScreen> {
  /// Picked presets, in the order they were picked.
  final List<HabitPreset> _picked = [];
  bool _saving = false;

  void _toggle(HabitPreset preset) {
    if (_picked.contains(preset)) {
      setState(() => _picked.remove(preset));
    } else if (_picked.length < HabitPreset.maxPicks) {
      setState(() => _picked.add(preset));
    } else {
      return;
    }
    unawaited(HapticFeedback.selectionClick());
  }

  /// Saves the picked presets as habits and moves on to FirstSquare.
  Future<void> _finish() async {
    final user = ref.read(signedInUserProvider);
    if (user == null || _saving) return;
    setState(() => _saving = true);
    final l10n = context.l10n;
    final dao = ref.read(appDatabaseProvider).habitsDao;
    for (final preset in _picked) {
      await dao.createHabit(
        userId: user.userId,
        name: preset.label(l10n),
        icon: preset.icon,
        color: preset.color.hex,
      );
      ref.track(AnalyticsEvent.habitCreated, {'onboarding': true});
    }
    if (_picked.isNotEmpty) unawaited(HapticFeedback.lightImpact());
    if (mounted) context.goNamed(AppRoute.firstSquare.name);
  }

  /// Opens the New habit form; once a habit is made there, finishes too.
  Future<void> _makeOwn() async {
    final created = await context.pushNamed<String>(
      AppRoute.createHabit.name,
    );
    if (created != null && mounted) await _finish();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // No back: the username is already claimed (prototype's back
            // led to Username, which a signed-in user can't revisit).
            const OnboardingHeader(step: 2),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  Spacing.md,
                  28,
                  Spacing.md,
                  Spacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Spacing.sm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          EmphasizedText(
                            l10n.firstHabitTitle,
                            emphasis: l10n.firstHabitTitleEmphasis,
                            style: context.bakasText.onboardingTitle,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            l10n.firstHabitBody,
                            style: textTheme.bodyMedium!.copyWith(
                              color: p.inkBody,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Spacing.mlg),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: _tileGap,
                      crossAxisSpacing: _tileGap,
                      // Grows with the text size so names never clip.
                      mainAxisExtent:
                          _tileHeight -
                          _tileTextHeight +
                          MediaQuery.textScalerOf(
                            context,
                          ).scale(_tileTextHeight),
                      children: [
                        for (final preset in HabitPreset.values)
                          _PresetTile(
                            name: preset.label(l10n),
                            hint: preset.hint(l10n),
                            color: preset.color.color,
                            selected: _picked.contains(preset),
                            onTap: _saving ? null : () => _toggle(preset),
                          ),
                      ],
                    ),
                    const SizedBox(height: _tileGap),
                    _MakeOwnButton(
                      label: l10n.firstHabitMakeOwn,
                      onTap: _saving ? null : _makeOwn,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.mlg,
                Spacing.sm,
                Spacing.mlg,
                Spacing.lg,
              ),
              child: Column(
                children: [
                  OnboardingStepLabel(
                    l10n.firstHabitPicked(
                      _picked.length,
                      HabitPreset.maxPicks,
                    ),
                  ),
                  const SizedBox(height: Spacing.sm),
                  BakasButton(
                    label: l10n.onboardingContinue,
                    loading: _saving,
                    onPressed: _picked.isEmpty ? null : _finish,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A starter habit: color dot, name and hint. Picked tiles turn ink and
/// their dot glows in the habit's color.
class _PresetTile extends StatelessWidget {
  const _PresetTile({
    required this.name,
    required this.hint,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final String hint;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final foreground = selected ? p.background : p.ink;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? p.ink : p.surfaceRaised,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_tileRadius),
          side: BorderSide(color: selected ? p.ink : p.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: Spacing.smd,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: _dotSize,
                  height: _dotSize,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(Radii.sm),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: color,
                              blurRadius: 10,
                              spreadRadius: 2,
                            ),
                          ]
                        : null,
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall!.copyWith(color: foreground),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelMedium!.copyWith(
                        color: foreground.withValues(alpha: 0.75),
                        letterSpacing: 0,
                        fontWeight: FontWeight.w400,
                        fontVariations: const [FontVariation.weight(400)],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dashed "+ Make my own" button.
class _MakeOwnButton extends StatelessWidget {
  const _MakeOwnButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      child: CustomPaint(
        painter: _DashedBorderPainter(color: p.handle),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(_tileRadius),
            child: SizedBox(
              height: _makeOwnHeight,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.add_rounded, size: 18, color: p.ink),
                  const SizedBox(width: Spacing.sm),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall!.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      fontVariations: const [FontVariation.weight(500)],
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

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color});

  final Color color;

  static const double _stroke = 1.5;
  static const double _dash = 6;
  static const double _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stroke / 2);
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(_tileRadius)),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += _dash + _gap) {
        canvas.drawPath(metric.extractPath(d, d + _dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color;
}
