import 'dart:typed_data';

int readU16Be(Uint8List bytes, int offset) {
  return (bytes[offset] << 8) | bytes[offset + 1];
}

int readU32Be(Uint8List bytes, int offset) {
  return (bytes[offset] << 24) |
      (bytes[offset + 1] << 16) |
      (bytes[offset + 2] << 8) |
      bytes[offset + 3];
}

int readU32Le(Uint8List bytes, int offset) {
  return bytes[offset] |
      (bytes[offset + 1] << 8) |
      (bytes[offset + 2] << 16) |
      (bytes[offset + 3] << 24);
}

int readI32Le(Uint8List bytes, int offset) => readU32Le(bytes, offset).toSigned(32);

int readU64Be(Uint8List bytes, int offset) {
  final hi = readU32Be(bytes, offset);
  final lo = readU32Be(bytes, offset + 4);
  return (hi << 32) | lo;
}

int indexOfBytes(Uint8List bytes, List<int> needle, int from) {
  final last = bytes.length - needle.length;
  for (var i = from; i <= last; i++) {
    var matched = true;
    for (var j = 0; j < needle.length; j++) {
      if (bytes[i + j] != needle[j]) {
        matched = false;
        break;
      }
    }
    if (matched) return i;
  }
  return -1;
}

bool looksLikeTiff(Uint8List bytes, int offset) {
  if (offset + 4 > bytes.length) return false;
  final b0 = bytes[offset];
  final b1 = bytes[offset + 1];
  final b2 = bytes[offset + 2];
  final b3 = bytes[offset + 3];
  return (b0 == 0x49 && b1 == 0x49 && b2 == 0x2A && b3 == 0x00) ||
      (b0 == 0x4D && b1 == 0x4D && b2 == 0x00 && b3 == 0x2A);
}
