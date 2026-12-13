// Renders the Bakas app icon — concept 01 "The lit square" from the
// "Concepts & brand" board — into the iOS and Android icon sets.
//
// Run from the project root after changing the artwork:
//   flutter test tool/app_icon/render_app_icon.dart
//
// It lives in tool/ (not test/) so CI doesn't rewrite icons on every run.
// The colors are the board's, not the app's theme tokens: the icon is a
// fixed piece of brand art, the same in light and dark.

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

// The board draws the icon on a 200 px tile; everything below is in those
// units and scaled to the output size.
const double _board = 200;
const double _tileRadius = 46;
const double _gridWidth = 122;
const double _cellGap = 10;
const double _cellRadius = 9;
const double _cellSize = (_gridWidth - 2 * _cellGap) / 3;

const _tileTop = Color(0xFF2E2A22);
const _tileBottom = Color(0xFF0E0D0A);
const _cellFill = Color(0x12FFFFFF); // rgba(255,255,255,0.07)
const _cellStroke = Color(0x1AFFFFFF); // rgba(255,255,255,0.10)
// The board's small-size test (60 / 40 / 29 px) drops the outline and
// brightens the fill so the grid still reads at home-screen size.
const _smallCellFill = Color(0x1AFFFFFF); // rgba(255,255,255,0.10)
const _tileHighlight = Color(0x2EFFFFFF); // rgba(255,255,255,0.18)
const _glowShadow = Color(0xA6ED963C); // rgba(237,150,60,0.65)
const _litHighlight = Color(0xB3FFFFFF); // rgba(255,255,255,0.7)
const _litColors = [
  Color(0xFFFFE9B8),
  Color(0xFFEDB868),
  Color(0xFFE0892F),
  Color(0xFFB4531B),
];
const _litStops = [0.0, 0.35, 0.7, 1.0];

/// The tile's background: CSS `linear-gradient(160deg, top 0%, bottom 70%)`
/// over [rect].
Paint _tilePaint(Rect rect) {
  const angle = 160 * math.pi / 180;
  final dir = Offset(math.sin(angle), -math.cos(angle));
  final length =
      rect.width * math.sin(angle).abs() + rect.height * math.cos(angle).abs();
  final from = rect.center - dir * (length / 2);
  final to = rect.center + dir * (length / 2);
  return Paint()
    ..shader = ui.Gradient.linear(
      from,
      to,
      const [_tileTop, _tileBottom],
      const [0, 0.7],
    );
}

/// The 3 × 3 grid with the center square lit, centered in [tile] (a square
/// standing for the board's 200 px tile). [small] uses the board's
/// small-size cells; only the 1024 px App Store icon is drawn in full.
void _paintGrid(
  Canvas canvas,
  Rect tile, {
  bool monochrome = false,
  bool small = true,
}) {
  final k = tile.width / _board;
  final origin = tile.center - const Offset(_gridWidth / 2, _gridWidth / 2) * k;
  for (var i = 0; i < 9; i++) {
    final cell = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        origin.dx + (i % 3) * (_cellSize + _cellGap) * k,
        origin.dy + (i ~/ 3) * (_cellSize + _cellGap) * k,
        _cellSize * k,
        _cellSize * k,
      ),
      const Radius.circular(_cellRadius) * k,
    );
    final lit = i == 4;
    if (monochrome) {
      // Android 13+ themed icons use only the alpha.
      canvas.drawRRect(
        cell,
        Paint()..color = Color(lit ? 0xFFFFFFFF : 0x59FFFFFF),
      );
      continue;
    }
    if (!lit && small) {
      canvas.drawRRect(cell, Paint()..color = _smallCellFill);
      continue;
    }
    if (!lit) {
      canvas
        ..drawRRect(cell, Paint()..color = _cellFill)
        ..drawRRect(
          cell.deflate(0.5 * k),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1, k)
            ..color = _cellStroke,
        );
      continue;
    }
    // box-shadow: 0 0 22px 6px — the glow around the lit day.
    canvas
      ..drawRRect(
        cell.inflate(6 * k),
        Paint()
          ..color = _glowShadow
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            Shadow.convertRadiusToSigma(22 * k),
          ),
      )
      // radial-gradient(circle at 35% 28%, …) to the farthest corner.
      ..drawRRect(
        cell,
        Paint()
          ..shader = ui.Gradient.radial(
            cell.outerRect.topLeft +
                Offset(0.35 * cell.width, 0.28 * cell.height),
            math.sqrt(0.65 * 0.65 + 0.72 * 0.72) * cell.width,
            _litColors,
            _litStops,
          ),
      )
      // inset 0 1px 0 — a thin light edge along the top.
      ..save()
      ..clipRRect(cell)
      ..drawRect(
        Rect.fromLTWH(cell.left, cell.top, cell.width, math.max(1, k)),
        Paint()..color = _litHighlight,
      )
      ..restore();
  }
}

/// iOS: a full-bleed square (iOS rounds the corners itself), no alpha.
void _paintIos(Canvas canvas, double size) {
  final rect = Rect.fromLTWH(0, 0, size, size);
  canvas.drawRect(rect, _tilePaint(rect));
  _paintGrid(canvas, rect, small: size < 1024);
}

/// Android before 8.0: the board's rounded tile on a transparent square,
/// with the launcher's usual margin (44 of 48 dp).
void _paintLegacy(Canvas canvas, double size) {
  final tile = Rect.fromCenter(
    center: Offset(size / 2, size / 2),
    width: size * 44 / 48,
    height: size * 44 / 48,
  );
  final k = tile.width / _board;
  final shape = RRect.fromRectAndRadius(
    tile,
    const Radius.circular(_tileRadius) * k,
  );
  canvas
    ..drawRRect(shape, _tilePaint(tile))
    ..save()
    ..clipRRect(shape)
    ..drawRect(
      Rect.fromLTWH(tile.left, tile.top, tile.width, math.max(1, k)),
      Paint()..color = _tileHighlight,
    )
    ..restore();
  _paintGrid(canvas, tile);
}

/// Android adaptive icon layers are 108 dp; the launcher shows the middle
/// 72 dp, which stands for the board's whole tile.
Rect _adaptiveTile(double size) => Rect.fromCenter(
  center: Offset(size / 2, size / 2),
  width: size * 72 / 108,
  height: size * 72 / 108,
);

void _paintAdaptiveBackground(Canvas canvas, double size) {
  final rect = Rect.fromLTWH(0, 0, size, size);
  canvas.drawRect(rect, _tilePaint(_adaptiveTile(size)));
}

void _paintAdaptiveForeground(Canvas canvas, double size) =>
    _paintGrid(canvas, _adaptiveTile(size));

void _paintAdaptiveMonochrome(Canvas canvas, double size) =>
    _paintGrid(canvas, _adaptiveTile(size), monochrome: true);

Future<void> _render(
  String path,
  int size,
  void Function(Canvas, double) paint, {
  bool opaque = false,
}) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder), size.toDouble());
  final image = await recorder.endRecording().toImage(size, size);
  final rgba = (await image.toByteData())!.buffer.asUint8List();
  image.dispose();
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(_encodePng(rgba, size, opaque: opaque));
}

/// A minimal PNG encoder, so the iOS icons can be saved without an alpha
/// channel (App Store Connect rejects a 1024 px icon that has one).
Uint8List _encodePng(Uint8List rgba, int size, {required bool opaque}) {
  final channels = opaque ? 3 : 4;
  final raw = BytesBuilder();
  for (var y = 0; y < size; y++) {
    raw.addByte(0); // no filter
    for (var x = 0; x < size; x++) {
      final i = (y * size + x) * 4;
      raw.add(rgba.sublist(i, i + channels));
    }
  }
  final header = ByteData(13)
    ..setUint32(0, size)
    ..setUint32(4, size)
    ..setUint8(8, 8) // bit depth
    ..setUint8(9, opaque ? 2 : 6); // RGB or RGBA
  final out = BytesBuilder()
    ..add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  _chunk(out, 'IHDR', header.buffer.asUint8List());
  _chunk(out, 'IDAT', zlib.encode(raw.takeBytes()));
  _chunk(out, 'IEND', const []);
  return out.takeBytes();
}

void _chunk(BytesBuilder out, String type, List<int> data) {
  final typed = [...type.codeUnits, ...data];
  out
    ..add((ByteData(4)..setUint32(0, data.length)).buffer.asUint8List())
    ..add(typed)
    ..add((ByteData(4)..setUint32(0, _crc32(typed))).buffer.asUint8List());
}

final List<int> _crcTable = List.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var c = 0xFFFFFFFF;
  for (final b in bytes) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >>> 8);
  }
  return c ^ 0xFFFFFFFF;
}

const _iosIcons = {
  'Icon-App-20x20@1x.png': 20,
  'Icon-App-20x20@2x.png': 40,
  'Icon-App-20x20@3x.png': 60,
  'Icon-App-29x29@1x.png': 29,
  'Icon-App-29x29@2x.png': 58,
  'Icon-App-29x29@3x.png': 87,
  'Icon-App-40x40@1x.png': 40,
  'Icon-App-40x40@2x.png': 80,
  'Icon-App-40x40@3x.png': 120,
  'Icon-App-60x60@2x.png': 120,
  'Icon-App-60x60@3x.png': 180,
  'Icon-App-76x76@1x.png': 76,
  'Icon-App-76x76@2x.png': 152,
  'Icon-App-83.5x83.5@2x.png': 167,
  'Icon-App-1024x1024@1x.png': 1024,
};

/// Android density buckets and their scale from mdpi (1 dp = 1 px).
const _densities = {
  'mdpi': 1.0,
  'hdpi': 1.5,
  'xhdpi': 2.0,
  'xxhdpi': 3.0,
  'xxxhdpi': 4.0,
};

void main() {
  test('render the app icon', () async {
    const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
    for (final MapEntry(key: name, value: size) in _iosIcons.entries) {
      await _render('$ios/$name', size, _paintIos, opaque: true);
    }

    const res = 'android/app/src/main/res';
    for (final MapEntry(key: bucket, value: scale) in _densities.entries) {
      final dir = '$res/mipmap-$bucket';
      final legacy = (48 * scale).round();
      final layer = (108 * scale).round();
      await _render('$dir/ic_launcher.png', legacy, _paintLegacy);
      await _render(
        '$dir/ic_launcher_background.png',
        layer,
        _paintAdaptiveBackground,
        opaque: true,
      );
      await _render(
        '$dir/ic_launcher_foreground.png',
        layer,
        _paintAdaptiveForeground,
      );
      await _render(
        '$dir/ic_launcher_monochrome.png',
        layer,
        _paintAdaptiveMonochrome,
      );
    }
  });
}
