import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Byte range of an embedded MP4 video inside an Android Motion Photo file.
class MotionPhotoVideoSpan {
  final int offset;
  final int length;

  const MotionPhotoVideoSpan({required this.offset, required this.length});
}

/// Lightweight pure-Dart parser for Android Motion Photos (Pixel, CameraX,
/// Samsung, Xiaomi, OPPO, vivo, OnePlus, Honor, etc.).
///
/// Supports:
/// - Standard Motion Photo XMP (`GCamera:MotionPhoto="1"` + `Container:Directory`
///   item with `Item:Semantic="MotionPhoto"` or `Item:Mime="video/..."` and `Item:Length`).
/// - Legacy MicroVideo XMP (`GCamera:MicroVideo="1"` + `GCamera:MicroVideoOffset`).
/// - Samsung `MotionPhoto_Data` marker (detected fast via `SEFT` trailer check).
///
/// Only reads file headers/trailers (~64 KB) so non-motion photos are rejected
/// in under a millisecond without loading the image into memory.
Future<MotionPhotoVideoSpan?> probeMotionPhoto(File file) async {
  final int fileLength;
  try {
    fileLength = await file.length();
  } catch (_) {
    return null;
  }
  if (fileLength < 128) return null;

  RandomAccessFile? raf;
  try {
    raf = await file.open();
    // 1. Read up to 64 KB from the start to inspect XMP metadata.
    final headSize = fileLength < 65536 ? fileLength : 65536;
    final headBytes = await raf.read(headSize);
    final candidateFromXmp = _parseXmpVideoOffset(headBytes, fileLength);
    if (candidateFromXmp != null) {
      final verified = await _verifyMp4Start(raf, fileLength, candidateFromXmp);
      if (verified != null) return verified;
    }

    // 2. Samsung Motion Photo fallback: fast-check for `SEFT` near EOF before scanning.
    final tailSize = fileLength < 64 ? fileLength : 64;
    await raf.setPosition(fileLength - tailSize);
    final tailBytes = await raf.read(tailSize);
    if (_indexOfAscii(tailBytes, 'SEFT') >= 0) {
      final markerEnd = await _findSamsungMotionMarkerEnd(raf, fileLength);
      if (markerEnd != null) {
        final verified = await _verifyMp4Start(raf, fileLength, markerEnd);
        if (verified != null) return verified;
      }
    }
  } catch (_) {
    return null;
  } finally {
    try {
      await raf?.close();
    } catch (_) {}
  }
  return null;
}

/// Extracts the embedded MP4 video from an Android Motion Photo into a cached
/// temporary `.mp4` file so `video_player` / ExoPlayer can play it directly.
Future<String?> extractMotionPhotoVideo(File file, {String? cacheKey}) async {
  final span = await probeMotionPhoto(file);
  if (span == null || span.length <= 0) return null;

  try {
    final tempDir = await getTemporaryDirectory();
    final cacheDir = Directory(p.join(tempDir.path, 'live_photo_cache'));
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    final stat = await file.stat();
    final keySource = '${cacheKey ?? file.path}:${stat.size}:${stat.modified.millisecondsSinceEpoch}';
    final fileName = '${_fnv1aHex(keySource)}.mp4';
    final outFile = File(p.join(cacheDir.path, fileName));
    if (await outFile.exists() && await outFile.length() == span.length) {
      return outFile.path;
    }

    final tmpFile = File('${outFile.path}.tmp');
    final raf = await file.open();
    final sink = tmpFile.openWrite();
    try {
      await raf.setPosition(span.offset);
      var remaining = span.length;
      const chunkSize = 65536;
      while (remaining > 0) {
        final toRead = remaining < chunkSize ? remaining : chunkSize;
        final chunk = await raf.read(toRead);
        if (chunk.isEmpty) break;
        sink.add(chunk);
        remaining -= chunk.length;
      }
      await sink.flush();
    } finally {
      await sink.close();
      await raf.close();
    }

    if (await tmpFile.exists() && await tmpFile.length() > 0) {
      if (await outFile.exists()) await outFile.delete();
      await tmpFile.rename(outFile.path);
      return outFile.path;
    }
  } catch (_) {
    return null;
  }
  return null;
}

/// Parses XMP in [headBytes] and returns the candidate byte offset where the
/// embedded MP4 starts, or null if no Motion Photo XMP is present.
int? _parseXmpVideoOffset(Uint8List headBytes, int fileLength) {
  final xmpStart = _indexOfAscii(headBytes, '<x:xmpmeta');
  if (xmpStart < 0) return null;
  final xmpEndTag = _indexOfAscii(headBytes, '</x:xmpmeta>', start: xmpStart);
  final sliceEnd = xmpEndTag >= 0 ? xmpEndTag + '</x:xmpmeta>'.length : headBytes.length;
  final xmp = latin1.decode(headBytes.sublist(xmpStart, sliceEnd), allowInvalid: true);

  // Format A: Motion Photo v2 (`GCamera:MotionPhoto="1"` + `Container:Directory`)
  if (RegExp(r'(?:GCamera:)?MotionPhoto\s*=\s*"1"').hasMatch(xmp)) {
    final length = _parseMotionPhotoContainerLength(xmp);
    if (length != null && length > 0 && length < fileLength) {
      return fileLength - length;
    }
  }

  // Format B: Legacy MicroVideo v1 (`GCamera:MicroVideo="1"` + `GCamera:MicroVideoOffset`)
  if (RegExp(r'(?:GCamera:)?MicroVideo\s*=\s*"1"').hasMatch(xmp)) {
    final match = RegExp(r'(?:GCamera:)?MicroVideoOffset\s*=\s*"(\d+)"').firstMatch(xmp);
    if (match != null) {
      final offsetFromEnd = int.tryParse(match.group(1)!);
      if (offsetFromEnd != null && offsetFromEnd > 0 && offsetFromEnd < fileLength) {
        return fileLength - offsetFromEnd;
      }
    }
  }

  return null;
}

int? _parseMotionPhotoContainerLength(String xmp) {
  // Match `<Container:Item .../>` or `<rdf:li ...>` elements describing items.
  final itemPattern = RegExp(r'<[^>]*Item\b[^>]*>', caseSensitive: false);
  for (final match in itemPattern.allMatches(xmp)) {
    final tag = match.group(0)!;
    final isMotionSemantic = RegExp(r'Semantic\s*=\s*"MotionPhoto"', caseSensitive: false).hasMatch(tag);
    final isVideoMime = RegExp(r'Mime\s*=\s*"video/', caseSensitive: false).hasMatch(tag);
    if (!isMotionSemantic && !isVideoMime) continue;
    final lenMatch = RegExp(r'Length\s*=\s*"(\d+)"', caseSensitive: false).firstMatch(tag);
    if (lenMatch != null) {
      final length = int.tryParse(lenMatch.group(1)!);
      if (length != null && length > 0) return length;
    }
  }
  return null;
}

/// Verifies an MP4 `ftyp` box starts at (or within ±64 bytes of) [candidateOffset].
Future<MotionPhotoVideoSpan?> _verifyMp4Start(
  RandomAccessFile raf,
  int fileLength,
  int candidateOffset,
) async {
  if (candidateOffset < 0 || candidateOffset >= fileLength - 12) return null;
  final windowStart = candidateOffset >= 64 ? candidateOffset - 64 : 0;
  final windowEnd = (candidateOffset + 80) < fileLength ? (candidateOffset + 80) : fileLength;
  await raf.setPosition(windowStart);
  final buf = await raf.read(windowEnd - windowStart);

  // First check exact candidateOffset.
  final relExact = candidateOffset - windowStart;
  if (_hasValidFtypBox(buf, relExact)) {
    return MotionPhotoVideoSpan(offset: candidateOffset, length: fileLength - candidateOffset);
  }

  // Fallback: search within the small window around candidateOffset for `ftyp`.
  var searchFrom = 0;
  while (searchFrom < buf.length) {
    final ftypIdx = _indexOfAscii(buf, 'ftyp', start: searchFrom);
    if (ftypIdx < 0) break;
    final boxStart = ftypIdx - 4;
    if (boxStart >= 0 && _hasValidFtypBox(buf, boxStart)) {
      final actualOffset = windowStart + boxStart;
      return MotionPhotoVideoSpan(offset: actualOffset, length: fileLength - actualOffset);
    }
    searchFrom = ftypIdx + 4;
  }
  return null;
}

bool _hasValidFtypBox(Uint8List buf, int boxStart) {
  if (boxStart < 0 || boxStart + 8 > buf.length) return false;
  if (buf[boxStart + 4] != 0x66 || // 'f'
      buf[boxStart + 5] != 0x74 || // 't'
      buf[boxStart + 6] != 0x79 || // 'y'
      buf[boxStart + 7] != 0x70) { // 'p'
    return false;
  }
  final boxSize = (buf[boxStart] << 24) |
      (buf[boxStart + 1] << 16) |
      (buf[boxStart + 2] << 8) |
      buf[boxStart + 3];
  return boxSize >= 12 && boxSize <= 256;
}

Future<int?> _findSamsungMotionMarkerEnd(RandomAccessFile raf, int fileLength) async {
  const marker = 'MotionPhoto_Data';
  const chunkSize = 65536;
  const overlap = 32;
  var pos = 0;
  while (pos < fileLength) {
    await raf.setPosition(pos);
    final toRead = (fileLength - pos) < chunkSize ? (fileLength - pos) : chunkSize;
    final buf = await raf.read(toRead);
    if (buf.isEmpty) break;
    final idx = _indexOfAscii(buf, marker);
    if (idx >= 0) {
      return pos + idx + marker.length;
    }
    if (pos + buf.length >= fileLength) break;
    pos += buf.length - overlap;
  }
  return null;
}

int _indexOfAscii(Uint8List bytes, String pattern, {int start = 0}) {
  final needle = pattern.codeUnits;
  final nLen = needle.length;
  final limit = bytes.length - nLen;
  if (nLen == 0 || start < 0 || start > limit) return -1;
  final first = needle[0];
  for (var i = start; i <= limit; i++) {
    if (bytes[i] != first) continue;
    var matched = true;
    for (var j = 1; j < nLen; j++) {
      if (bytes[i + j] != needle[j]) {
        matched = false;
        break;
      }
    }
    if (matched) return i;
  }
  return -1;
}

String _fnv1aHex(String input) {
  var hash = 0x811c9dc5;
  for (final unit in input.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}
