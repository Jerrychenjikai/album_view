import 'dart:typed_data';

import 'binary_readers.dart';

/// Reads pixel `(width, height)` from common still-image headers.
(int, int)? sizeOfImageHeader(Uint8List bytes, String ext) {
  if (ext == '.jpg' || ext == '.jpeg') return _jpegSize(bytes);
  if (ext == '.png') return _pngSize(bytes);
  if (ext == '.gif') return _gifSize(bytes);
  if (ext == '.bmp') return _bmpSize(bytes);
  if (ext == '.webp') return _webpSize(bytes);
  if (ext == '.tif' || ext == '.tiff' || ext == '.dng') return _tiffSize(bytes);
  return null;
}

/// Scans all JPEG segments for an APP1 `Exif\0\0` payload and returns its
/// raw TIFF bytes. Covers JPEGs whose EXIF segment sits after a large ICC
/// profile or XMP block (beyond `package:exif`'s 4 KB scan window).
Uint8List? extractJpegExifFromBytes(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return null;
  var i = 2;
  while (i + 4 < bytes.length) {
    if (bytes[i] != 0xFF) {
      i++;
      continue;
    }
    while (i < bytes.length && bytes[i] == 0xFF) {
      i++;
    }
    if (i >= bytes.length) break;
    final marker = bytes[i++];
    if (marker == 0xD8) continue;
    if (marker == 0xD9 || marker == 0xDA) break;
    if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) continue;
    if (i + 1 >= bytes.length) break;
    final length = (bytes[i] << 8) | bytes[i + 1];
    if (length < 2 || i + length > bytes.length) break;
    if (marker == 0xE1 && length >= 16) {
      final dataStart = i + 2;
      if (bytes[dataStart] == 0x45 &&
          bytes[dataStart + 1] == 0x78 &&
          bytes[dataStart + 2] == 0x69 &&
          bytes[dataStart + 3] == 0x66 &&
          bytes[dataStart + 4] == 0x00 &&
          bytes[dataStart + 5] == 0x00) {
        final tiffStart = dataStart + 6;
        final segEnd = i + length;
        if (tiffStart + 8 <= segEnd && looksLikeTiff(bytes, tiffStart)) {
          return Uint8List.sublistView(bytes, tiffStart, segEnd);
        }
      }
    }
    i += length;
  }
  return null;
}

(int, int)? _jpegSize(Uint8List bytes) {
  if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) return null;
  var i = 2;
  while (i + 8 < bytes.length) {
    if (bytes[i] != 0xFF) {
      i++;
      continue;
    }
    while (i < bytes.length && bytes[i] == 0xFF) {
      i++;
    }
    if (i >= bytes.length) break;
    final marker = bytes[i];
    i++;
    if (marker == 0xD8) continue;
    if (marker == 0xD9 || marker == 0xDA) break;
    if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) continue;
    if (i + 1 >= bytes.length) break;
    final length = (bytes[i] << 8) | bytes[i + 1];
    if (length < 2 || i + length > bytes.length) break;
    const sof = {0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB};
    if (sof.contains(marker) && i + 6 < bytes.length) {
      final height = (bytes[i + 3] << 8) | bytes[i + 4];
      final width = (bytes[i + 5] << 8) | bytes[i + 6];
      if (width > 0 && height > 0) return (width, height);
    }
    i += length;
  }
  return null;
}

(int, int)? _pngSize(Uint8List bytes) {
  if (bytes.length < 24) return null;
  const sig = [0x89, 0x50, 0x4E, 0x47];
  for (var i = 0; i < 4; i++) {
    if (bytes[i] != sig[i]) return null;
  }
  final width = readU32Be(bytes, 16);
  final height = readU32Be(bytes, 20);
  if (width <= 0 || height <= 0) return null;
  return (width, height);
}

(int, int)? _gifSize(Uint8List bytes) {
  if (bytes.length < 10) return null;
  final head = String.fromCharCodes(bytes.sublist(0, 3));
  if (head != 'GIF') return null;
  final width = bytes[6] | (bytes[7] << 8);
  final height = bytes[8] | (bytes[9] << 8);
  if (width <= 0 || height <= 0) return null;
  return (width, height);
}

(int, int)? _bmpSize(Uint8List bytes) {
  if (bytes.length < 26 || bytes[0] != 0x42 || bytes[1] != 0x4D) return null;
  final width = readI32Le(bytes, 18).abs();
  final height = readI32Le(bytes, 22).abs();
  if (width <= 0 || height <= 0) return null;
  return (width, height);
}

(int, int)? _webpSize(Uint8List bytes) {
  if (bytes.length < 30) return null;
  if (String.fromCharCodes(bytes.sublist(0, 4)) != 'RIFF') return null;
  if (String.fromCharCodes(bytes.sublist(8, 12)) != 'WEBP') return null;
  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final type = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    final size = readU32Le(bytes, offset + 4);
    final data = offset + 8;
    if (type == 'VP8X' && data + 10 <= bytes.length) {
      final width = 1 + (bytes[data + 4] | (bytes[data + 5] << 8) | (bytes[data + 6] << 16));
      final height = 1 + (bytes[data + 7] | (bytes[data + 8] << 8) | (bytes[data + 9] << 16));
      if (width > 0 && height > 0) return (width, height);
    }
    if (type == 'VP8 ' && data + 10 <= bytes.length) {
      final found = indexOfBytes(bytes, const [0x9D, 0x01, 0x2A], data);
      if (found >= 0 && found + 7 <= bytes.length) {
        final width = (bytes[found + 3] | (bytes[found + 4] << 8)) & 0x3FFF;
        final height = (bytes[found + 5] | (bytes[found + 6] << 8)) & 0x3FFF;
        if (width > 0 && height > 0) return (width, height);
      }
    }
    if (size <= 0) break;
    offset = data + size + (size.isOdd ? 1 : 0);
  }
  return null;
}

(int, int)? _tiffSize(Uint8List bytes) {
  if (bytes.length < 8) return null;
  final little = bytes[0] == 0x49 && bytes[1] == 0x49;
  final big = bytes[0] == 0x4D && bytes[1] == 0x4D;
  if (!little && !big) return null;
  int u16(int o) => little ? bytes[o] | (bytes[o + 1] << 8) : (bytes[o] << 8) | bytes[o + 1];
  int u32(int o) => little ? readU32Le(bytes, o) : readU32Be(bytes, o);
  if (u16(2) != 42) return null;
  final ifd = u32(4);
  if (ifd <= 0 || ifd + 2 >= bytes.length) return null;
  final count = u16(ifd);
  int? width;
  int? height;
  for (var entry = 0; entry < count; entry++) {
    final at = ifd + 2 + entry * 12;
    if (at + 12 > bytes.length) break;
    final tag = u16(at);
    final value = u32(at + 8);
    if (tag == 256) width = value;
    if (tag == 257) height = value;
  }
  if (width == null || height == null || width <= 0 || height <= 0) return null;
  return (width, height);
}
