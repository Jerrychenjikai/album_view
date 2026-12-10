import 'dart:io';

import 'package:flutter/services.dart';

const MethodChannel _macosThumbChannel = MethodChannel('lighttable/macos_thumb');

/// Extracts a JPEG thumbnail for a video (or fallback image) on macOS via
/// AVFoundation's `AVAssetImageGenerator` on a background queue.
Future<Uint8List?> macosFileThumbnail(String path, {int maxEdge = 480}) async {
  if (!Platform.isMacOS) return null;
  try {
    final bytes = await _macosThumbChannel.invokeMethod<Uint8List>('thumbnail', <String, Object>{
      'path': path,
      'maxEdge': maxEdge,
    });
    if (bytes == null || bytes.isEmpty) return null;
    return bytes;
  } catch (_) {
    return null;
  }
}
