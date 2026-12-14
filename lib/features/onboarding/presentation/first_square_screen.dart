import 'package:bakas/core/router/app_route.dart';
import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/utils/today.dart';
import 'package:bakas/features/onboarding/presentation/onboarding_progress.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:bakas/shared/widgets/bakas_button.dart';
import 'package:bakas/shared/widgets/emphasized_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

const int _columns = 7;
const int _rows = 5;
const double _gridWidth = 284;
const double _cellHeight = 34;
const double _cellGap = 8;
const double _litScale = 1.15;

/// How long today's square takes to ignite.
const Duration _igniteDuration = Duration(milliseconds: 600);

/// Onboarding step 3 — the prototype's FirstSquare: five empty weeks with
/// today's square lighting up, then "Light up today" opens the check-in.
///
/// The prototype's "Import past photos" link waits on the gallery-import
/// decision (PROJECT_PLAN.md §11).
class FirstSquareScreen extends ConsumerWidget {
  const FirstSquareScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final p = context.palette;
    // Today sits in the last row, under its weekday (Sunday first).
    final todayIndex =
        _columns * (_rows - 1) + ref.watch(todayProvider).weekday;

    return Scaffold(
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Large text: the label wraps instead of pushing the bars
                  // off screen.
                  Flexible(
                    child: OnboardingStepLabel(
                      l10n.onboardingStepLong(3, onboardingSteps),
                    ),
                  ),
                  const SizedBox(width: Spacing.smd),
                  const OnboardingStepBars(step: 3),
                ],
              ),
            ),
            // Centered in the space left, scrolling on small screens or
            // large text.
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(height: Spacing.xxl),
                        Semantics(
                          label: l10n.firstSquareGridSemantics,
                          image: true,
                          child: _FirstGrid(litIndex: todayIndex),
                        ),
                        const SizedBox(height: 40),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Spacing.xl,
                          ),
                          child: Column(
                            children: [
                              EmphasizedText(
                                l10n.firstSquareTitle,
                                emphasis: l10n.firstSquareTitleEmphasis,
                                style: context.bakasText.onboardingTitle,
                              ),
                              const SizedBox(height: Spacing.smd),
                              Text(
                                l10n.firstSquareBody,
                                textAlign: TextAlign.center,
                                style:
                                    Theme.of(
                                      context,
                                    ).textTheme.bodyLarge!.copyWith(
                                      color: p.inkBody,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: Spacing.xl),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Spacing.mlg,
                0,
                Spacing.mlg,
                Spacing.lg,
              ),
              child: BakasButton(
                label: l10n.firstSquareCta,
                variant: BakasButtonVariant.accent,
                onPressed: () => context.goNamed(AppRoute.checkIn.name),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 7 × 5 empty squares; [litIndex] ignites (glows and grows) on arrival.
class _FirstGrid extends StatelessWidget {
  const _FirstGrid({required this.litIndex});

  final int litIndex;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return SizedBox(
      width: _gridWidth,
      child: GridView.count(
        crossAxisCount: _columns,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: _cellGap,
        crossAxisSpacing: _cellGap,
        mainAxisExtent: _cellHeight,
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < _columns * _rows; i++)
            if (i == litIndex)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: reduceMotion ? 1 : 0, end: 1),
                duration: reduceMotion ? Duration.zero : _igniteDuration,
                curve: Curves.easeOutBack,
                builder: (context, t, _) => Transform.scale(
                  scale: 1 + (_litScale - 1) * t,
                  child: _Cell(
                    color: Color.lerp(p.gridEmpty, p.glow3, t.clamp(0, 1))!,
                    shadows: [
                      BoxShadow(
                        color: p.glow2.withValues(alpha: 0.35 * t.clamp(0, 1)),
                        spreadRadius: 6,
                      ),
                      BoxShadow(
                        color: p.gridGlow.withValues(
                          alpha: p.gridGlow.a * t.clamp(0, 1),
                        ),
                        blurRadius: 28,
                        spreadRadius: 6,
                      ),
                    ],
                  ),
                ),
              )
            else
              _Cell(color: p.gridEmpty),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.color, this.shadows});

  final Color color;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(Radii.md),
      boxShadow: shadows,
    ),
  );
}
