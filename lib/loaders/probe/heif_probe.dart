import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'binary_readers.dart';

class HeifProbe {
  final int? width;
  final int? height;
  final Uint8List? exifTiff;

  const HeifProbe({this.width, this.height, this.exifTiff});
}

class _IlocEntry {
  final int constructionMethod;
  final int dataReferenceIndex;
  final List<(int offset, int length)> extents;

  const _IlocEntry({
    required this.constructionMethod,
    required this.dataReferenceIndex,
    required this.extents,
  });
}

class _HeifMeta {
  final int? width;
  final int? height;
  final _IlocEntry? exifLoc;
  final int? idatStart;
  final int? idatEnd;

  const _HeifMeta({
    this.width,
    this.height,
    this.exifLoc,
    this.idatStart,
    this.idatEnd,
  });
}

const int _maxHeifMetaBytes = 16 * 1024 * 1024;
const int _maxExifPayloadBytes = 4 * 1024 * 1024;

/// Seeks directly to the top-level `meta` box and EXIF extents in a HEIC/HEIF
/// file so EXIF stored past 2 MB is still decoded without reading the whole file.
Future<HeifProbe> probeHeifFile(File file) async {
  int? width;
  int? height;
  Uint8List? exifTiff;

  final length = await file.length();
  if (length < 12) return const HeifProbe();

  final raf = await file.open();
  try {
    final metaRegion = await _findTopLevelBox(raf, length, 'meta');
    if (metaRegion != null) {
      final (metaContentStart, metaContentEnd) = metaRegion;
      final metaSize = metaContentEnd - metaContentStart;
      if (metaSize > 4 && metaSize <= _maxHeifMetaBytes) {
        await raf.setPosition(metaContentStart);
        final metaBytes = await raf.read(metaSize);
        final meta = _parseHeifMeta(metaBytes, 0, metaBytes.length);
        width = meta.width;
        height = meta.height;
        final loc = meta.exifLoc;
        if (loc != null && loc.dataReferenceIndex == 0 && loc.extents.isNotEmpty) {
          Uint8List? payload;
          if (loc.constructionMethod == 0) {
            payload = await _readExtentsFromFile(raf, length, loc.extents);
          } else if (loc.constructionMethod == 1 && meta.idatStart != null && meta.idatEnd != null) {
            payload = _readExtentsFromBytes(metaBytes, meta.idatStart!, meta.idatEnd!, loc.extents);
          }
          if (payload != null) {
            exifTiff = _sliceHeifExifTiff(payload);
          }
        }
      }
    }
  } catch (_) {
    // Keep any partial dimensions we already decoded.
  } finally {
    await raf.close();
  }

  return HeifProbe(width: width, height: height, exifTiff: exifTiff);
}

HeifProbe probeHeifBytes(Uint8List bytes) {
  var cursor = 0;
  while (cursor + 8 <= bytes.length) {
    var size = readU32Be(bytes, cursor);
    final type = String.fromCharCodes(bytes.sublist(cursor + 4, cursor + 8));
    var header = 8;
    if (size == 1) {
      if (cursor + 16 > bytes.length) break;
      size = readU64Be(bytes, cursor + 8);
      header = 16;
    } else if (size == 0) {
      size = bytes.length - cursor;
    }
    if (size < header) break;
    final contentStart = cursor + header;
    final contentEnd = math.min(cursor + size, bytes.length);
    if (type == 'meta') {
      final meta = _parseHeifMeta(bytes, contentStart, contentEnd);
      Uint8List? exifTiff;
      final loc = meta.exifLoc;
      if (loc != null && loc.dataReferenceIndex == 0 && loc.extents.isNotEmpty) {
        Uint8List? payload;
        if (loc.constructionMethod == 0) {
          payload = _readExtentsFromBytes(bytes, 0, bytes.length, loc.extents);
        } else if (loc.constructionMethod == 1 && meta.idatStart != null && meta.idatEnd != null) {
          payload = _readExtentsFromBytes(bytes, meta.idatStart!, meta.idatEnd!, loc.extents);
        }
        if (payload != null) {
          exifTiff = _sliceHeifExifTiff(payload);
        }
      }
      return HeifProbe(width: meta.width, height: meta.height, exifTiff: exifTiff);
    }
    if (contentEnd <= cursor) break;
    cursor = contentEnd;
  }
  return const HeifProbe();
}

Future<(int contentStart, int contentEnd)?> _findTopLevelBox(
  RandomAccessFile raf,
  int fileLength,
  String targetType,
) async {
  var cursor = 0;
  while (cursor + 8 <= fileLength) {
    await raf.setPosition(cursor);
    final header = await raf.read(8);
    if (header.length < 8) break;
    var size = readU32Be(header, 0);
    final type = String.fromCharCodes(header.sublist(4, 8));
    var headerSize = 8;
    if (size == 1) {
      if (cursor + 16 > fileLength) break;
      final extSize = await raf.read(8);
      if (extSize.length < 8) break;
      size = readU64Be(extSize, 0);
      headerSize = 16;
    } else if (size == 0) {
      size = fileLength - cursor;
    }
    if (size < headerSize) break;
    final contentStart = cursor + headerSize;
    final contentEnd = math.min(cursor + size, fileLength);
    if (type == targetType) {
      return (contentStart, contentEnd);
    }
    if (contentEnd <= cursor) break;
    cursor = contentEnd;
  }
  return null;
}

Future<Uint8List?> _readExtentsFromFile(
  RandomAccessFile raf,
  int fileLength,
  List<(int offset, int length)> extents,
) async {
  var total = 0;
  for (final (offset, len) in extents) {
    if (offset < 0 || len < 0 || offset + len > fileLength) return null;
    total += len;
    if (total > _maxExifPayloadBytes) return null;
  }
  if (total == 0) return null;
  if (extents.length == 1) {
    final (offset, len) = extents.first;
    await raf.setPosition(offset);
    final data = await raf.read(len);
    return data.length == len ? data : null;
  }
  final out = Uint8List(total);
  var writeAt = 0;
  for (final (offset, len) in extents) {
    await raf.setPosition(offset);
    final data = await raf.read(len);
    if (data.length != len) return null;
    out.setRange(writeAt, writeAt + len, data);
    writeAt += len;
  }
  return out;
}

Uint8List? _readExtentsFromBytes(
  Uint8List bytes,
  int baseStart,
  int baseEnd,
  List<(int offset, int length)> extents,
) {
  var total = 0;
  for (final (offset, len) in extents) {
    final start = baseStart + offset;
    if (offset < 0 || len < 0 || start + len > baseEnd || start + len > bytes.length) return null;
    total += len;
    if (total > _maxExifPayloadBytes) return null;
  }
  if (total == 0) return null;
  if (extents.length == 1) {
    final (offset, len) = extents.first;
    final start = baseStart + offset;
    return Uint8List.sublistView(bytes, start, start + len);
  }
  final out = Uint8List(total);
  var writeAt = 0;
  for (final (offset, len) in extents) {
    final start = baseStart + offset;
    out.setRange(writeAt, writeAt + len, bytes, start);
    writeAt += len;
  }
  return out;
}

/// Parses a `meta` box payload (starting at its 4-byte FullBox version/flags).
_HeifMeta _parseHeifMeta(Uint8List bytes, int metaStart, int metaEnd) {
  if (metaStart + 4 >= metaEnd || metaEnd > bytes.length) return const _HeifMeta();

  int? width;
  int? height;
  int? exifItemId;
  Map<int, _IlocEntry>? iloc;
  int? idatStart;
  int? idatEnd;

  void walkIprp(int start, int end) {
    var cursor = start;
    while (cursor + 8 <= end) {
      var size = readU32Be(bytes, cursor);
      final type = String.fromCharCodes(bytes.sublist(cursor + 4, cursor + 8));
      var header = 8;
      if (size == 1) {
        if (cursor + 16 > end) break;
        size = readU64Be(bytes, cursor + 8);
        header = 16;
      } else if (size == 0) {
        size = end - cursor;
      }
      if (size < header) break;
      final contentStart = cursor + header;
      final contentEnd = math.min(cursor + size, end);
      if (type == 'ipco') {
        walkIprp(contentStart, contentEnd);
      } else if (type == 'ispe' && contentStart + 12 <= contentEnd) {
        final w = readU32Be(bytes, contentStart + 4);
        final h = readU32Be(bytes, contentStart + 8);
        if (w > 0 && h > 0 && (width == null || w * h > width! * (height ?? 0))) {
          width = w;
          height = h;
        }
      }
      if (contentEnd <= cursor) break;
      cursor = contentEnd;
    }
  }

  var cursor = metaStart + 4; // skip FullBox version + flags
  while (cursor + 8 <= metaEnd) {
    var size = readU32Be(bytes, cursor);
    final type = String.fromCharCodes(bytes.sublist(cursor + 4, cursor + 8));
    var header = 8;
    if (size == 1) {
      if (cursor + 16 > metaEnd) break;
      size = readU64Be(bytes, cursor + 8);
      header = 16;
    } else if (size == 0) {
      size = metaEnd - cursor;
    }
    if (size < header) break;
    final contentStart = cursor + header;
    final contentEnd = math.min(cursor + size, metaEnd);
    if (type == 'iprp') {
      walkIprp(contentStart, contentEnd);
    } else if (type == 'iinf') {
      exifItemId ??= _parseIinfExifId(bytes, contentStart, contentEnd);
    } else if (type == 'iloc') {
      iloc ??= _parseIloc(bytes, contentStart, contentEnd);
    } else if (type == 'idat') {
      idatStart = contentStart;
      idatEnd = contentEnd;
    }
    if (contentEnd <= cursor) break;
    cursor = contentEnd;
  }

  return _HeifMeta(
    width: width,
    height: height,
    exifLoc: (exifItemId != null && iloc != null) ? iloc[exifItemId] : null,
    idatStart: idatStart,
    idatEnd: idatEnd,
  );
}

int? _parseIinfExifId(Uint8List bytes, int start, int end) {
  if (start + 6 > end) return null;
  final version = bytes[start];
  int entryCount;
  int cursor;
  if (version == 0) {
    entryCount = readU16Be(bytes, start + 4);
    cursor = start + 6;
  } else {
    if (start + 8 > end) return null;
    entryCount = readU32Be(bytes, start + 4);
    cursor = start + 8;
  }

  var seen = 0;
  while (cursor + 8 <= end && seen < entryCount) {
    var size = readU32Be(bytes, cursor);
    final type = String.fromCharCodes(bytes.sublist(cursor + 4, cursor + 8));
    var header = 8;
    if (size == 1) {
      if (cursor + 16 > end) break;
      size = readU64Be(bytes, cursor + 8);
      header = 16;
    } else if (size == 0) {
      size = end - cursor;
    }
    if (size < header) break;
    final contentStart = cursor + header;
    final contentEnd = math.min(cursor + size, end);
    if (type == 'infe' && contentStart + 12 <= contentEnd) {
      seen++;
      final infeVersion = bytes[contentStart];
      if (infeVersion == 2 && contentStart + 12 <= contentEnd) {
        final itemId = readU16Be(bytes, contentStart + 4);
        final itemType = String.fromCharCodes(bytes.sublist(contentStart + 8, contentStart + 12));
        if (itemType == 'Exif') return itemId;
      } else if (infeVersion == 3 && contentStart + 14 <= contentEnd) {
        final itemId = readU32Be(bytes, contentStart + 4);
        final itemType = String.fromCharCodes(bytes.sublist(contentStart + 10, contentStart + 14));
        if (itemType == 'Exif') return itemId;
      }
    }
    if (contentEnd <= cursor) break;
    cursor = contentEnd;
  }
  return null;
}

Map<int, _IlocEntry> _parseIloc(Uint8List bytes, int start, int end) {
  final result = <int, _IlocEntry>{};
  if (start + 8 > end) return result;
  final version = bytes[start];
  if (version > 2) return result;

  var cursor = start + 4; // skip FullBox version + flags
  final offsetSize = (bytes[cursor] >> 4) & 0x0F;
  final lengthSize = bytes[cursor] & 0x0F;
  final baseOffsetSize = (bytes[cursor + 1] >> 4) & 0x0F;
  final indexSize = (version == 1 || version == 2) ? (bytes[cursor + 1] & 0x0F) : 0;
  cursor += 2;

  int itemCount;
  if (version < 2) {
    if (cursor + 2 > end) return result;
    itemCount = readU16Be(bytes, cursor);
    cursor += 2;
  } else {
    if (cursor + 4 > end) return result;
    itemCount = readU32Be(bytes, cursor);
    cursor += 4;
  }

  int? readUint(int size) {
    if (size == 0) return 0;
    if (cursor + size > end) return null;
    final int value;
    if (size == 2) {
      value = readU16Be(bytes, cursor);
    } else if (size == 4) {
      value = readU32Be(bytes, cursor);
    } else if (size == 8) {
      value = readU64Be(bytes, cursor);
    } else {
      return null;
    }
    cursor += size;
    return value;
  }

  for (var i = 0; i < itemCount; i++) {
    final itemId = readUint(version < 2 ? 2 : 4);
    if (itemId == null) break;
    var constructionMethod = 0;
    if (version == 1 || version == 2) {
      final rawMethod = readUint(2);
      if (rawMethod == null) break;
      constructionMethod = rawMethod & 0x0F;
    }
    final dataRefIndex = readUint(2);
    final baseOffset = readUint(baseOffsetSize);
    final extentCount = readUint(2);
    if (dataRefIndex == null || baseOffset == null || extentCount == null) break;

    final extents = <(int, int)>[];
    var ok = true;
    for (var e = 0; e < extentCount; e++) {
      if ((version == 1 || version == 2) && indexSize > 0) {
        if (readUint(indexSize) == null) {
          ok = false;
          break;
        }
      }
      final extentOffset = readUint(offsetSize);
      final extentLength = readUint(lengthSize);
      if (extentOffset == null || extentLength == null) {
        ok = false;
        break;
      }
      extents.add((baseOffset + extentOffset, extentLength));
    }
    if (!ok) break;
    result[itemId] = _IlocEntry(
      constructionMethod: constructionMethod,
      dataReferenceIndex: dataRefIndex,
      extents: extents,
    );
  }
  return result;
}

Uint8List? _sliceHeifExifTiff(Uint8List payload) {
  if (payload.length < 10) return null;
  final tiffOffset = readU32Be(payload, 0);
  final start = 4 + tiffOffset;
  if (start >= 4 && start + 8 <= payload.length && looksLikeTiff(payload, start)) {
    return Uint8List.sublistView(payload, start);
  }
  final scanLimit = math.min(payload.length - 8, 32);
  for (var i = 0; i <= scanLimit; i++) {
    if (looksLikeTiff(payload, i)) {
      return Uint8List.sublistView(payload, i);
    }
  }
  return null;
}
