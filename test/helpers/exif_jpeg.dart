import 'dart:convert';
import 'dart:typed_data';

/// A tiny JPEG header carrying only an EXIF `DateTimeOriginal` of [taken]
/// (`2024:03:05 18:42:10`), enough for the EXIF reader; null [taken] gives
/// one with no EXIF at all.
Uint8List exifJpeg(String? taken) {
  if (taken == null) return Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]);
  final date = ascii.encode('$taken\u0000');
  final tiff = BytesBuilder()
    // Big-endian TIFF header, IFD0 at 8.
    ..add([0x4D, 0x4D, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08])
    // IFD0: one entry, the Exif IFD pointer (0x8769, LONG) → 26.
    ..add([0x00, 0x01])
    ..add([0x87, 0x69, 0x00, 0x04, 0x00, 0x00, 0x00, 0x01])
    ..add([0x00, 0x00, 0x00, 0x1A])
    ..add([0x00, 0x00, 0x00, 0x00])
    // Exif IFD: DateTimeOriginal (0x9003, ASCII, 20 bytes) → 44.
    ..add([0x00, 0x01])
    ..add([0x90, 0x03, 0x00, 0x02, 0x00, 0x00, 0x00, date.length])
    ..add([0x00, 0x00, 0x00, 0x2C])
    ..add([0x00, 0x00, 0x00, 0x00])
    ..add(date);
  final payload = [...ascii.encode('Exif'), 0, 0, ...tiff.toBytes()];
  final length = payload.length + 2;
  return Uint8List.fromList([
    0xFF, 0xD8, // SOI
    0xFF, 0xE1, length >> 8, length & 0xFF, ...payload, // APP1
    0xFF, 0xD9, // EOI
  ]);
}
