import 'dart:ui' as ui;

import 'package:bakas/core/theme/app_theme.dart';
import 'package:bakas/core/theme/tokens.dart';
import 'package:bakas/features/memories/domain/day_light.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The day light shader, or null on a phone that can't run it (a gradient in
/// the same colors is drawn then). Overridden in tests.
final FutureProvider<ui.FragmentProgram?> dayLightProgramProvider =
    FutureProvider<ui.FragmentProgram?>((ref) async {
      try {
        return await ui.FragmentProgram.fromAsset('shaders/day_light.frag');
      } on Object {
        return null;
      }
    });

/// A past day's light behind the Day screen, falling from the top into the
/// usual background (decided Dec 2026). It stands still, and fades in once
/// when the day opens. Plain background without a [light].
class DayLightBackground extends ConsumerWidget {
  const DayLightBackground({required this.light, super.key});

  final DayLight? light;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final base = context.palette.memoryBackground;
    final brightness = Theme.of(context).brightness;
    final program = ref.watch(dayLightProgramProvider);
    final Widget child;
    if (light case final light? when !program.isLoading) {
      final color = light.color(brightness);
      child = _StillLight(
        key: ValueKey((color, light.rains)),
        program: program.value,
        light: color,
        base: base,
        rains: light.rains,
      );
    } else {
      child = const SizedBox.expand();
    }
    return ColoredBox(
      color: base,
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : dayLightFade,
        layoutBuilder: (current, previous) => Stack(
          fit: StackFit.expand,
          children: [...previous, ?current],
        ),
        child: child,
      ),
    );
  }
}

class _StillLight extends StatefulWidget {
  const _StillLight({
    required this.program,
    required this.light,
    required this.base,
    required this.rains,
    super.key,
  });

  final ui.FragmentProgram? program;
  final Color light;
  final Color base;
  final bool rains;

  @override
  State<_StillLight> createState() => _StillLightState();
}

class _StillLightState extends State<_StillLight> {
  ui.FragmentShader? _shader;

  /// The shader's picture, so scrolling over it never runs it again.
  ui.Image? _image;
  Size? _imageSize;

  @override
  void initState() {
    super.initState();
    _shader = widget.program?.fragmentShader();
  }

  @override
  void didUpdateWidget(_StillLight old) {
    super.didUpdateWidget(old);
    // The background changes step by step while the theme does.
    if (old.base != widget.base || old.light != widget.light) {
      _imageSize = null;
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    _shader?.dispose();
    super.dispose();
  }

  ui.Image? _render(Size size) {
    final shader = _shader;
    if (shader == null || size.isEmpty) return null;
    if (size == _imageSize) return _image;
    _imageSize = size;
    _image?.dispose();
    _image = null;
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height);
    var i = 2;
    for (final color in [widget.light, widget.base]) {
      for (final channel in [color.r, color.g, color.b, color.a]) {
        shader.setFloat(i++, channel);
      }
    }
    shader.setFloat(i, widget.rains ? 1 : 0);
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(Offset.zero & size, Paint()..shader = shader);
    final picture = recorder.endRecording();
    try {
      // One pixel per point: soft light needs no more, and it's a ninth of
      // the memory on a sharp screen.
      _image = picture.toImageSync(size.width.ceil(), size.height.ceil());
    } on Object {
      _image = null;
    } finally {
      picture.dispose();
    }
    return _image;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => CustomPaint(
      size: constraints.biggest,
      painter: DayLightPainter(
        image: _render(constraints.biggest),
        light: widget.light,
        base: widget.base,
      ),
    ),
  );
}

/// Draws the shader's [image], or without one a gradient in its colors.
class DayLightPainter extends CustomPainter {
  const DayLightPainter({
    required this.image,
    required this.light,
    required this.base,
  });

  final ui.Image? image;
  final Color light;
  final Color base;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (image case final image?) {
      canvas.drawImageRect(
        image,
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
        rect,
        Paint()..filterQuality = FilterQuality.medium,
      );
      return;
    }
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // Follows the shader's fade.
          colors: [light, Color.lerp(light, base, 0.75)!, base],
          stops: const [0, 0.36, 0.72],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(DayLightPainter old) =>
      old.image != image || old.light != light || old.base != base;
}
