import 'package:bakas/core/media/voice_note.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// How tall a silent bar is, as a share of the full height.
const double _quietest = 0.2;

/// A voice note's waveform: [voiceBarCount] rounded bars, the first [filled]
/// share of them in [color] and the rest in [dimColor]. Spreads over the
/// width it's given.
class VoiceBars extends StatelessWidget {
  const VoiceBars({
    required this.levels,
    required this.filled,
    required this.height,
    required this.barWidth,
    required this.color,
    required this.dimColor,
    super.key,
  });

  /// Loudness of each bar, 0–1. Missing ones are silent.
  final List<double> levels;

  /// 0–1.
  final double filled;
  final double height;
  final double barWidth;
  final Color color;
  final Color dimColor;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(double.infinity, height),
    painter: _BarsPainter(
      levels: levels,
      filled: (filled * voiceBarCount).round(),
      barWidth: barWidth,
      color: color,
      dimColor: dimColor,
    ),
  );
}

class _BarsPainter extends CustomPainter {
  const _BarsPainter({
    required this.levels,
    required this.filled,
    required this.barWidth,
    required this.color,
    required this.dimColor,
  });

  final List<double> levels;
  final int filled;
  final double barWidth;
  final Color color;
  final Color dimColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= barWidth) return; // No room for a waveform.
    final step = (size.width - barWidth) / (voiceBarCount - 1);
    // Narrow (large text beside it): thinner bars rather than touching ones.
    final width = step < barWidth * 1.4 ? step / 1.4 : barWidth;
    final radius = Radius.circular(width / 2);
    final lit = Paint()..color = color;
    final dim = Paint()..color = dimColor;
    for (var i = 0; i < voiceBarCount; i++) {
      final level = i < levels.length ? levels[i].clamp(0, 1) : 0;
      final height = size.height * (_quietest + (1 - _quietest) * level);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * step, (size.height - height) / 2, width, height),
          radius,
        ),
        i < filled ? lit : dim,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      filled != old.filled ||
      barWidth != old.barWidth ||
      color != old.color ||
      dimColor != old.dimColor ||
      !listEquals(levels, old.levels);
}
