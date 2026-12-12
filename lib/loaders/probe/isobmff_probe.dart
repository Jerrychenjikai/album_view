import 'dart:typed_data';

import 'binary_readers.dart';

class VideoProbe {
  final int? width;
  final int? height;
  final Duration? duration;
  final DateTime? capturedAt;

  const VideoProbe({this.width, this.height, this.duration, this.capturedAt});
}

/// Parses ISO BMFF (`mp4`, `mov`, `m4v`, `3gp`) container metadata boxes.
VideoProbe probeIsoBmff(Uint8List bytes) {
  int? width;
  int? height;
  int? timescale;
  int? durationUnits;
  int? creationSeconds;

  void walk(int start, int end) {
    var cursor = start;
    while (cursor + 8 <= end && cursor + 8 <= bytes.length) {
      var size = readU32Be(bytes, cursor);
      final type = String.fromCharCodes(bytes.sublist(cursor + 4, cursor + 8));
      var header = 8;
      if (size == 1) {
        if (cursor + 16 > bytes.length) break;
        size = readU64Be(bytes, cursor + 8);
        header = 16;
      } else if (size == 0) {
        size = end - cursor;
      }
      if (size < header) break;
      final contentStart = cursor + header;
      final contentEnd = cursor + size;
      final limit = contentEnd > bytes.length ? bytes.length : contentEnd;
      if (type == 'moov' || type == 'trak' || type == 'mdia') {
        walk(contentStart, limit);
      } else if (type == 'mvhd' && contentStart + 20 <= limit) {
        final version = bytes[contentStart];
        if (version == 1 && contentStart + 32 <= limit) {
          creationSeconds ??= readU64Be(bytes, contentStart + 4);
          timescale = readU32Be(bytes, contentStart + 20);
          durationUnits = readU64Be(bytes, contentStart + 24);
        } else if (contentStart + 20 <= limit) {
          creationSeconds ??= readU32Be(bytes, contentStart + 4);
          timescale = readU32Be(bytes, contentStart + 12);
          durationUnits = readU32Be(bytes, contentStart + 16);
        }
      } else if (type == 'tkhd' && limit - contentStart >= 8) {
        final rawW = readU32Be(bytes, limit - 8) / 65536.0;
        final rawH = readU32Be(bytes, limit - 4) / 65536.0;
        final w = rawW.round();
        final h = rawH.round();
        if (w > 0 && h > 0 && (width == null || w * h > (width! * (height ?? 0)))) {
          width = w;
          height = h;
        }
      }
      if (contentEnd <= cursor) break;
      cursor = contentEnd;
      if (cursor > bytes.length) break;
    }
  }

  walk(0, bytes.length);
  Duration? duration;
  if (timescale != null && timescale! > 0 && durationUnits != null && durationUnits! > 0) {
    duration = Duration(milliseconds: (durationUnits! * 1000 / timescale!).round());
  }
  return VideoProbe(
    width: width,
    height: height,
    duration: duration,
    capturedAt: _macEpoch(creationSeconds),
  );
}

DateTime? _macEpoch(int? seconds) {
  if (seconds == null || seconds <= 0) return null;
  final date = DateTime.utc(1904, 1, 1).add(Duration(seconds: seconds));
  if (date.year < 1975 || date.year > 2100) return null;
  return date.toLocal();
}
