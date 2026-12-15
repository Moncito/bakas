import 'dart:async';

import 'package:bakas/core/db/tables/profiles.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:flutter/material.dart';

/// The gradient colors of a [SquareLight], light to deep.
List<Color> squareLightColors(SquareLight light) => switch (light) {
  SquareLight.amber => SquareLightColors.amber,
  SquareLight.coral => SquareLightColors.coral,
  SquareLight.green => SquareLightColors.green,
  SquareLight.blue => SquareLightColors.blue,
  SquareLight.violet => SquareLightColors.violet,
};

/// The glow around a [SquareLight].
Color squareLightGlow(SquareLight light) => switch (light) {
  SquareLight.amber => SquareLightColors.amberGlow,
  SquareLight.coral => SquareLightColors.coralGlow,
  SquareLight.green => SquareLightColors.greenGlow,
  SquareLight.blue => SquareLightColors.blueGlow,
  SquareLight.violet => SquareLightColors.violetGlow,
};

/// The radial gradient that fills a [SquareLight] (prototype: circle at
/// 35 % 28 %).
Gradient squareLightGradient(SquareLight light) {
  final colors = squareLightColors(light);
  return RadialGradient(
    center: const Alignment(-0.3, -0.44),
    radius: 1,
    colors: colors,
  );
}

/// The user's square — their avatar (prototype Profile and EditProfile): a
/// glowing rounded square in their chosen light that slowly breathes. Still
/// with Reduce Motion.
class ProfileSquare extends StatefulWidget {
  const ProfileSquare({
    required this.light,
    this.size = 52,
    this.radius = 15,
    super.key,
  });

  final SquareLight light;
  final double size;
  final double radius;

  @override
  State<ProfileSquare> createState() => _ProfileSquareState();
}

class _ProfileSquareState extends State<ProfileSquare>
    with SingleTickerProviderStateMixin {
  /// One breath in and out (prototype: 4 s).
  static const Duration _breath = Duration(seconds: 4);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _breath,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller
        ..stop()
        ..value = 0.5;
    } else if (!_controller.isAnimating) {
      unawaited(_controller.repeat(reverse: true));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glow = squareLightGlow(widget.light);
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(_controller.value);
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: squareLightGradient(widget.light),
              borderRadius: BorderRadius.circular(widget.radius),
              boxShadow: [
                BoxShadow(
                  color: glow,
                  blurRadius: 12 + 14 * t,
                  spreadRadius: 2 + 6 * t,
                ),
              ],
            ),
            child: child,
          );
        },
        child: SizedBox.square(dimension: widget.size),
      ),
    );
  }
}
