import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/core/theme/typography.dart';
import 'package:bakas/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Weeks of placeholder squares (prototype Skeleton: 21).
const int _skeletonWeeks = 21;

/// Home while it loads (prototype Skeleton): the page's shapes in quiet
/// stone, gently pulsing — still with Reduce Motion — and "LOADING YOUR
/// DAY…" for everyone, screen readers included.
class HomeSkeleton extends StatefulWidget {
  const HomeSkeleton({super.key});

  @override
  State<HomeSkeleton> createState() => _HomeSkeletonState();
}

class _HomeSkeletonState extends State<HomeSkeleton>
    with SingleTickerProviderStateMixin {
  /// One shimmer, dim to bright and back (prototype: 1.4 s).
  static const Duration _shimmer = Duration(milliseconds: 1400);

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: _shimmer,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..stop()
        ..value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true).ignore();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = context.palette;
    final opacity = Tween<double>(begin: 0.55, end: 1).animate(
      CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
    );

    Widget block(double width, double height, {double radius = 6}) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: p.gridEmpty,
        borderRadius: BorderRadius.circular(radius),
      ),
    );

    return Semantics(
      label: l10n.homeLoading,
      container: true,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: FadeTransition(
                opacity: opacity,
                child: ListView(
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    Spacing.md,
                    Spacing.md,
                    Spacing.md,
                    0,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Spacing.sm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          block(150, 12),
                          const SizedBox(height: Spacing.smd),
                          block(260, 34, radius: 10),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Container(
                      height: 168,
                      padding: const EdgeInsets.fromLTRB(
                        Spacing.md,
                        18,
                        Spacing.md,
                        18,
                      ),
                      decoration: BoxDecoration(
                        color: p.surfaceRaised,
                        borderRadius: BorderRadius.circular(Radii.card),
                        border: Border.all(color: p.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          block(140, 12),
                          const SizedBox(height: 14),
                          Expanded(
                            child: ClipRect(
                              child: Wrap(
                                direction: Axis.vertical,
                                spacing: GridMetrics.cellGap,
                                runSpacing: GridMetrics.cellGap,
                                children: [
                                  for (var i = 0; i < _skeletonWeeks * 7; i++)
                                    block(
                                      GridMetrics.cellSize,
                                      GridMetrics.cellSize,
                                      radius: 3,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Spacing.smd),
                    Row(
                      children: [
                        for (var i = 0; i < 3; i++) ...[
                          if (i > 0) const SizedBox(width: Spacing.sm),
                          Expanded(
                            child: Container(
                              height: 64,
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(Radii.lg),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: Spacing.lg),
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const SizedBox(height: Spacing.sm),
                      Container(
                        height: ControlSizes.large,
                        decoration: BoxDecoration(
                          color: p.surfaceRaised,
                          borderRadius: BorderRadius.circular(Radii.lg),
                          border: Border.all(color: p.border),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: Spacing.xl),
                child: Text(
                  l10n.homeLoading.toUpperCase(),
                  style: Theme.of(
                    context,
                  ).textTheme.labelSmall!.mono.copyWith(color: p.inkBody),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
