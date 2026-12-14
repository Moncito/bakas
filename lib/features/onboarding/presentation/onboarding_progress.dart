import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_icon_button.dart';
import 'package:flutter/material.dart';

/// Number of onboarding steps: Username, FirstHabit, FirstSquare.
const int onboardingSteps = 3;

const double _barWidth = 24;
const double _barHeight = 4;

/// The step bars: finished steps in ink, the current one in coral.
class OnboardingStepBars extends StatelessWidget {
  const OnboardingStepBars({required this.step, super.key});

  /// 1-based current step.
  final int step;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= onboardingSteps; i++) ...[
            if (i > 1) const SizedBox(width: 6),
            Container(
              width: _barWidth,
              height: _barHeight,
              decoration: BoxDecoration(
                color: i < step
                    ? p.ink
                    : i == step
                    ? p.accent
                    : p.gridEmpty,
                borderRadius: BorderRadius.circular(_barHeight / 2),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Mono "1 OF 3"-style progress label.
class OnboardingStepLabel extends StatelessWidget {
  const OnboardingStepLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.labelMedium!.mono.copyWith(
      color: context.palette.inkSecondary,
      letterSpacing: 0,
    ),
  );
}

/// Top bar of Username and FirstHabit: optional back button, then the
/// "N OF 3" label and step bars, centered.
class OnboardingHeader extends StatelessWidget {
  const OnboardingHeader({required this.step, this.onBack, super.key});

  final int step;

  /// Shows the back button when set.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Spacing.md,
        Spacing.sm,
        Spacing.md,
        0,
      ),
      child: Row(
        children: [
          SizedBox.square(
            dimension: ControlSizes.touch,
            child: onBack == null
                ? null
                : BakasIconButton(
                    icon: Icons.chevron_left_rounded,
                    semanticLabel: l10n.onboardingBack,
                    onPressed: onBack,
                  ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: OnboardingStepLabel(
                    l10n.onboardingStep(step, onboardingSteps),
                  ),
                ),
                const SizedBox(width: Spacing.smd),
                OnboardingStepBars(step: step),
              ],
            ),
          ),
          const SizedBox(width: ControlSizes.touch),
        ],
      ),
    );
  }
}
