import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/media_asset.dart';
import '../models/world_cities.dart';
import '../share/share_card.dart';
import '../share/share_live_photo_composer.dart';
import 'preview/share_thumb_tile.dart';

/// Reads encoded bytes for a single [asset], preferring thumbnails when
/// [useThumbnails] is `true` and originals otherwise.
Future<Uint8List?> loadShareAssetBytes(
  MediaAsset asset, {
  required bool useThumbnails,
  required Future<String?> Function(MediaAsset asset) resolveOriginal,
  required void Function(MediaAsset asset) onNeedThumb,
}) async {
  if (useThumbnails) {
    final memory = asset.thumbnailBytes;
    if (memory != null && memory.isNotEmpty) return memory;
    final thumb = asset.thumbnailPath;
    if (thumb != null && thumb.isNotEmpty && await File(thumb).exists()) {
      return File(thumb).readAsBytes();
    }
    onNeedThumb(asset);
    try {
      final path = await resolveOriginal(asset);
      if (path != null && path.isNotEmpty && await File(path).exists()) {
        return await File(path).readAsBytes();
      }
    } catch (_) {}
    return null;
  }
  try {
    final path = await resolveOriginal(asset);
    if (path != null && path.isNotEmpty && await File(path).exists()) {
      return await File(path).readAsBytes();
    }
  } catch (_) {}
  final thumb = asset.thumbnailPath;
  if (thumb != null && thumb.isNotEmpty && await File(thumb).exists()) {
    return File(thumb).readAsBytes();
  }
  final memory = asset.thumbnailBytes;
  if (memory != null && memory.isNotEmpty) return memory;
  onNeedThumb(asset);
  return null;
}

/// Builds a [ShareRenderPayload] for [assets] with the current caption and
/// holiday sticker settings.
Future<ShareRenderPayload> collectSharePayload({
  required List<MediaAsset> assets,
  required bool useThumbnails,
  required Future<String?> Function(MediaAsset asset) resolveOriginal,
  required void Function(MediaAsset asset) onNeedThumb,
  required String watermark,
  required String languageCode,
  required ShareCaptionFont captionFont,
  required ShareDateFormat dateFormat,
  required bool showCity,
  required bool showHolidayStickers,
  required int stickerRoll,
}) async {
  final photos = <Uint8List>[];
  final photoDates = <DateTime?>[];
  final photoLocations = <String?>[];
  final photoSeeds = <String>[];
  for (final asset in assets) {
    final bytes = await loadShareAssetBytes(
      asset,
      useThumbnails: useThumbnails,
      resolveOriginal: resolveOriginal,
      onNeedThumb: onNeedThumb,
    );
    if (bytes != null && bytes.isNotEmpty) {
      photos.add(bytes);
      photoDates.add(asset.createdAt);
      final city = showCity ? asset.gps?.cityName : null;
      photoLocations.add(city == null || city.isEmpty ? null : localizeCityName(city, languageCode));
      photoSeeds.add(stickerRoll == 0 ? '${asset.id}-share' : '${asset.id}-share-$stickerRoll');
    }
  }
  return ShareRenderPayload(
    photos: photos,
    dates: photoDates,
    locations: photoLocations,
    seeds: photoSeeds,
    watermark: watermark,
    languageCode: languageCode,
    captionFont: captionFont,
    dateFormat: dateFormat,
    showHolidayStickers: showHolidayStickers,
  );
}

/// Composes multi-layer Live Photo assets for a share card and invokes either
/// [customExporter] or the platform [ShareLivePhotoComposer.exportAndShare].
Future<bool> exportShareLivePhoto({
  required File stillFile,
  required Uint8List stillBytes,
  required String styleId,
  required List<MediaAsset> pickedAssets,
  required Set<int> liveIndices,
  required ShareRenderPayload payload,
  required Future<String?> Function(MediaAsset asset) resolveLivePhotoVideo,
  required Map<String, bool> includeAudioById,
  required Rect? origin,
  required String fileName,
  required String subject,
  Future<bool> Function({
    required String stillPath,
    required List<ShareLivePhotoSlotInput> slots,
    Rect? shareOrigin,
  })? customExporter,
}) async {
  if (liveIndices.isEmpty) return false;
  final layers = await composeShareCardLayers(
    payload.photos,
    livePhotoIndices: liveIndices,
    styleId: styleId,
    watermark: payload.watermark,
    photoDates: payload.dates,
    photoLocations: payload.locations,
    photoSeeds: payload.seeds,
    languageCode: payload.languageCode,
    captionFont: payload.captionFont,
    dateFormat: payload.dateFormat,
    showHolidayStickers: payload.showHolidayStickers,
    maxDimension: 1440,
  );
  if (layers.liveLayers.isEmpty) return false;

  final dir = await getTemporaryDirectory();
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final baseFile = File(p.join(dir.path, 'lighttable-base-$stamp.png'));
  await baseFile.writeAsBytes(layers.basePng, flush: true);

  final slotInputs = <ShareLivePhotoSlotInput>[];
  for (var i = 0; i < layers.liveLayers.length; i++) {
    final layer = layers.liveLayers[i];
    if (layer.slot.photoIndex >= pickedAssets.length) continue;
    final videoPath = await resolveLivePhotoVideo(pickedAssets[layer.slot.photoIndex]);
    if (videoPath == null || videoPath.isEmpty) continue;
    String? overlayPath;
    if (layer.overlayPng.isNotEmpty) {
      final ovFile = File(p.join(dir.path, 'lighttable-ov-$stamp-$i.png'));
      await ovFile.writeAsBytes(layer.overlayPng, flush: true);
      overlayPath = ovFile.path;
    }
    slotInputs.add(
      ShareLivePhotoSlotInput(
        slot: layer.slot,
        videoPath: videoPath,
        overlayPngPath: overlayPath,
        includeAudio: includeAudioById[pickedAssets[layer.slot.photoIndex].id] ?? true,
      ),
    );
  }
  if (slotInputs.isEmpty) return false;

  if (customExporter != null) {
    return customExporter(stillPath: stillFile.path, slots: slotInputs, shareOrigin: origin);
  }

  return ShareLivePhotoComposer.exportAndShare(
    stillPath: stillFile.path,
    stillBytes: stillBytes,
    basePngPath: baseFile.path,
    slots: slotInputs,
    fileName: fileName,
    subject: subject,
    shareOrigin: origin,
  );
}
