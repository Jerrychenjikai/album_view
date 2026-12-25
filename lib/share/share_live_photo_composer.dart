import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'share_card.dart';

/// Pairs one photo window [slot] on a share card with its Live Photo video file
/// and optional transparent foreground [overlayPngPath] (drawn immediately on
/// top of this slot's video so borders, shadows, pins, stickers, and upper cards
/// occlude lower videos).
class ShareLivePhotoSlotInput {
  final SharePhotoSlot slot;
  final String videoPath;
  final String? overlayPngPath;
  final bool includeAudio;

  const ShareLivePhotoSlotInput({
    required this.slot,
    required this.videoPath,
    this.overlayPngPath,
    this.includeAudio = true,
  });

  Map<String, Object?> toMap() => {
        ...slot.toMap(),
        'videoPath': videoPath,
        'includeAudio': includeAudio,
        if (overlayPngPath != null) 'overlayPngPath': overlayPngPath,
      };
}

/// Result of native Live Photo composition.
class ComposedLivePhoto {
  final String stillPath;
  final String videoPath;

  const ComposedLivePhoto({required this.stillPath, required this.videoPath});
}

/// Packs a static JPEG and an MP4 video into a single standards-compliant
/// Android Motion Photo v2 JPEG (`GCamera:MotionPhoto="1"` + `Container:Directory`).
Uint8List packAndroidMotionPhoto(Uint8List jpegBytes, Uint8List mp4Bytes) {
  if (jpegBytes.length < 4 || jpegBytes[0] != 0xFF || jpegBytes[1] != 0xD8 || mp4Bytes.isEmpty) {
    return jpegBytes;
  }

  final xmpXml = '''
<x:xmpmeta xmlns:x="adobe:ns:meta/" x:xmptk="Adobe XMP Core">
 <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
  <rdf:Description rdf:about=""
    xmlns:GCamera="http://ns.google.com/photos/1.0/camera/"
    xmlns:Container="http://ns.google.com/photos/1.0/container/"
    xmlns:Item="http://ns.google.com/photos/1.0/container/item/"
    GCamera:MotionPhoto="1"
    GCamera:MotionPhotoVersion="1"
    GCamera:MotionPhotoPresentationTimestampUs="0">
   <Container:Directory>
    <rdf:Seq>
     <rdf:li rdf:parseType="Resource">
      <Container:Item
        Item:Mime="image/jpeg"
        Item:Semantic="Primary"/>
     </rdf:li>
     <rdf:li rdf:parseType="Resource">
      <Container:Item
        Item:Mime="video/mp4"
        Item:Semantic="MotionPhoto"
        Item:Length="${mp4Bytes.length}"/>
     </rdf:li>
    </rdf:Seq>
   </Container:Directory>
  </rdf:Description>
 </rdf:RDF>
</x:xmpmeta>''';

  const header = 'http://ns.adobe.com/xap/1.0/\x00';
  final headerBytes = ascii.encode(header);
  final xmpBytes = utf8.encode(xmpXml);
  final payloadLen = headerBytes.length + xmpBytes.length;
  final segmentLen = payloadLen + 2; // includes the 2 length bytes themselves

  final out = BytesBuilder(copy: false);
  // JPEG SOI
  out.add(jpegBytes.sublist(0, 2));
  // APP1 XMP segment
  out.add([0xFF, 0xE1, (segmentLen >> 8) & 0xFF, segmentLen & 0xFF]);
  out.add(headerBytes);
  out.add(xmpBytes);
  // Rest of JPEG bytes + appended MP4
  out.add(jpegBytes.sublist(2));
  out.add(mp4Bytes);
  return out.toBytes();
}

/// Platform channel bridge to native iOS (AVFoundation / PHLivePhoto) and
/// Android (MediaCodec / MediaMuxer) Live Photo composition.
class ShareLivePhotoComposer {
  static const MethodChannel _channel = MethodChannel('com.jikaichen.album_viewer/live_photo_composer');

  /// Composes a Live Photo video where all [slots] play simultaneously inside
  /// their exact windows on top of [basePngPath] (with each slot's transparent
  /// foreground overlay PNG composited directly above it), while [stillPath]
  /// is used as the full-resolution static cover image.
  ///
  /// On iOS, also writes Apple Live Photo MakerNote asset identifier metadata
  /// into a paired JPEG and MOV.
  static Future<ComposedLivePhoto?> compose({
    required String stillPath,
    required String basePngPath,
    required List<ShareLivePhotoSlotInput> slots,
  }) async {
    if (slots.isEmpty) return null;
    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final pairedStillPath = p.join(dir.path, 'lighttable-live-$stamp.jpg');
    final videoExt = Platform.isIOS ? 'mov' : 'mp4';
    final outputVideoPath = p.join(dir.path, 'lighttable-live-$stamp.$videoExt');

    final result = await _channel.invokeMapMethod<String, dynamic>('composeLivePhoto', {
      'stillPath': stillPath,
      'basePngPath': basePngPath,
      'pairedStillPath': pairedStillPath,
      'outputVideoPath': outputVideoPath,
      'slots': [for (final item in slots) item.toMap()],
    });
    if (result == null) return null;
    final outStill = (result['stillPath'] as String?) ?? stillPath;
    final outVideo = result['videoPath'] as String?;
    if (outVideo == null || outVideo.isEmpty || !await File(outVideo).exists()) {
      return null;
    }
    return ComposedLivePhoto(stillPath: outStill, videoPath: outVideo);
  }

  /// iOS: presents the native share sheet with a real `PHLivePhoto` object so
  /// iOS Photos / AirDrop / Messages treat it as a Live Photo.
  static Future<bool> shareIosLivePhoto({
    required String stillPath,
    required String videoPath,
    Rect? shareOrigin,
  }) async {
    if (!Platform.isIOS) return false;
    final ok = await _channel.invokeMethod<bool>('shareLivePhoto', {
      'stillPath': stillPath,
      'videoPath': videoPath,
      if (shareOrigin != null) 'originX': shareOrigin.left,
      if (shareOrigin != null) 'originY': shareOrigin.top,
      if (shareOrigin != null) 'originW': shareOrigin.width,
      if (shareOrigin != null) 'originH': shareOrigin.height,
    });
    return ok ?? false;
  }

  /// End-to-end mobile Live Photo export: composes the multi-slot layered video
  /// natively, then shares a genuine `PHLivePhoto` on iOS or a Motion Photo JPEG
  /// on Android.
  static Future<bool> exportAndShare({
    required String stillPath,
    required Uint8List stillBytes,
    required String basePngPath,
    required List<ShareLivePhotoSlotInput> slots,
    required String fileName,
    required String subject,
    Rect? shareOrigin,
  }) async {
    try {
      final composed = await compose(
        stillPath: stillPath,
        basePngPath: basePngPath,
        slots: slots,
      );
      if (composed == null) return false;
      if (Platform.isIOS) {
        return await shareIosLivePhoto(
          stillPath: composed.stillPath,
          videoPath: composed.videoPath,
          shareOrigin: shareOrigin,
        );
      }
      if (Platform.isAndroid) {
        final mp4Bytes = await File(composed.videoPath).readAsBytes();
        final motionBytes = packAndroidMotionPhoto(stillBytes, mp4Bytes);
        final dir = await getTemporaryDirectory();
        final motionFile = File(p.join(dir.path, 'lighttable-share-live.jpg'));
        await motionFile.writeAsBytes(motionBytes, flush: true);
        await Share.shareXFiles(
          [XFile(motionFile.path, mimeType: 'image/jpeg', name: fileName)],
          subject: subject,
          sharePositionOrigin: shareOrigin,
        );
        return true;
      }
    } catch (e, st) {
      assert(() {
        // ignore: avoid_print
        print('ShareLivePhotoComposer.exportAndShare failed: $e\n$st');
        return true;
      }());
      return false;
    }
    return false;
  }
}
