import 'dart:math' as math;

import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/palette.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:flutter/material.dart';

/// Tile geometry of the app icon (prototype Welcome and Splash).
@immutable
class _IconMetrics {
  const _IconMetrics({
    required this.size,
    required this.radius,
    required this.gridWidth,
    required this.cellHeight,
    required this.cellRadius,
    required this.cellGap,
  });

  final double size;
  final double radius;
  final double gridWidth;
  final double cellHeight;
  final double cellRadius;
  final double cellGap;
}

const _welcome = _IconMetrics(
  size: 132,
  radius: 30,
  gridWidth: 82,
  cellHeight: 22,
  cellRadius: 6,
  cellGap: 7,
);

const _splash = _IconMetrics(
  size: 120,
  radius: 28,
  gridWidth: 74,
  cellHeight: 20,
  cellRadius: 5,
  cellGap: 6,
);

/// Where the center square's glow is strongest while it ignites (prototype
/// Splash `bkIgnite`: brightest at 60 %, then settling).
const double _ignitePeak = 0.6;

/// How much brighter and wider the glow is at its peak than at rest.
const double _peakBoost = 0.3;
const double _peakExtraBlur = 12;
const double _peakExtraSpread = 5;

/// The app icon: a dark tile with a 3 × 3 grid whose center square glows.
///
/// Welcome shows it lit; Splash ([AppIconTile.splash]) ignites the center
/// square as [ignite] goes from 0 to 1.
class AppIconTile extends StatelessWidget {
  const AppIconTile({super.key}) : _metrics = _welcome, ignite = 1;

  const AppIconTile.splash({required this.ignite, super.key})
    : _metrics = _splash;

  /// 0 = the center square is dark like the others, 1 = fully lit.
  final double ignite;

  final _IconMetrics _metrics;

  bool get _isSplash => identical(_metrics, _splash);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final m = _metrics;
    return Container(
      width: m.size,
      height: m.size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(m.radius),
        gradient: _isSplash
            // Splash: `linear-gradient(160deg, border 0%, splash 70%)`.
            ? LinearGradient(
                begin: const Alignment(-0.34, -0.94),
                end: const Alignment(0.34, 0.94),
                stops: const [0, 0.7],
                colors: [p.border, SplashColors.background],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                stops: const [0, 0.7],
                colors: [p.border, p.background],
              ),
        boxShadow: [
          BoxShadow(
            color: _isSplash ? SplashColors.tileShadow : p.shadow,
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: SizedBox(
        width: m.gridWidth,
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: m.cellGap,
          crossAxisSpacing: m.cellGap,
          mainAxisExtent: m.cellHeight,
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < 9; i++)
              if (i == 4)
                _CenterSquare(radius: m.cellRadius, ignite: ignite)
              else
                _darkSquare(p, m.cellRadius),
          ],
        ),
      ),
    );
  }
}

Widget _darkSquare(BakasPalette p, double radius) => DecoratedBox(
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    color: p.ink.withValues(alpha: 0.08),
  ),
);

class _CenterSquare extends StatelessWidget {
  const _CenterSquare({required this.radius, required this.ignite});

  final double radius;
  final double ignite;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = ignite.clamp(0.0, 1.0);
    // 0 → 1 up to the peak, then back to 0 at rest.
    final bump = t < _ignitePeak
        ? t / _ignitePeak
        : 1 - (t - _ignitePeak) / (1 - _ignitePeak);
    final strength = t < _ignitePeak
        ? bump * (1 + _peakBoost)
        : 1 + _peakBoost * bump;
    final lit = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.44),
          radius: 1,
          colors: [p.glow1, p.glow2, p.glow3, p.glow4],
          stops: const [0, 0.35, 0.7, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: p.gridGlow.withValues(
              alpha: math.min(1, p.gridGlow.a * strength),
            ),
            blurRadius: 18 + _peakExtraBlur * bump,
            spreadRadius: 5 + _peakExtraSpread * bump,
          ),
        ],
      ),
    );
    if (t >= 1) return lit;
    return Stack(
      fit: StackFit.expand,
      children: [
        _darkSquare(p, radius),
        if (t > 0) Opacity(opacity: t, child: lit),
      ],
    );
  }
}
