import 'package:flutter/widgets.dart';

/// The tab bar glyphs from the v1 prototype (24×24 viewBox, 2 px stroke).
enum TabGlyph { today, memories, friends, you }

/// Draws a [TabGlyph] in [color], scaled to [size].
class TabIcon extends StatelessWidget {
  const TabIcon(this.glyph, {required this.color, this.size = 22, super.key});

  final TabGlyph glyph;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _TabGlyphPainter(glyph, color)),
    );
  }
}

class _TabGlyphPainter extends CustomPainter {
  _TabGlyphPainter(this.glyph, this.color);

  final TabGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    switch (glyph) {
      case TabGlyph.today:
        // Four rounded squares.
        for (final (x, y) in [
          (3.0, 3.0),
          (14.0, 3.0),
          (3.0, 14.0),
          (14.0, 14.0),
        ]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x, y, 7, 7),
              const Radius.circular(1.5),
            ),
            stroke,
          );
        }
      case TabGlyph.memories:
        // A clock.
        canvas
          ..drawCircle(const Offset(12, 12), 9, stroke)
          ..drawPath(
            Path()
              ..moveTo(12, 7)
              ..lineTo(12, 12)
              ..lineTo(15, 14),
            stroke,
          );
      case TabGlyph.friends:
        // Two people.
        canvas
          ..drawCircle(const Offset(9, 8), 3.5, stroke)
          ..drawPath(
            Path()
              ..moveTo(2.5, 20)
              ..cubicTo(3.3, 16.5, 5.9, 14.5, 9, 14.5)
              ..cubicTo(12.1, 14.5, 14.7, 16.5, 15.5, 20)
              ..moveTo(16, 4.5)
              ..arcToPoint(
                const Offset(16, 11.5),
                radius: const Radius.circular(3.5),
              )
              ..moveTo(18, 14.8)
              ..cubicTo(20, 15.4, 21.2, 17.2, 21.6, 20),
            stroke,
          );
      case TabGlyph.you:
        // One person.
        canvas
          ..drawCircle(const Offset(12, 8), 4, stroke)
          ..drawPath(
            Path()
              ..moveTo(4, 21)
              ..cubicTo(5, 17, 8, 15, 12, 15)
              ..cubicTo(16, 15, 19, 17, 20, 21),
            stroke,
          );
    }
  }

  @override
  bool shouldRepaint(_TabGlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}
