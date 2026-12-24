import 'dart:io';
import 'dart:typed_data';

import 'package:android_intent_plus/android_intent.dart';
import 'package:path/path.dart' as p;
import 'package:photo_manager/photo_manager.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/media_asset.dart';
import '../models/media_filter.dart';
import 'image_loader.dart';
import 'media_probe.dart';
import 'motion_photo.dart';
import 'thumbnail_cache.dart';

/// System photo library reader shared by the iOS and Android loaders.
///
/// Uses the single "all photos" album so items are not duplicated across
/// user albums. Date bounds in [MediaFilter] are pushed into PhotoManager;
/// kind, GPS and name filters are applied again in Dart.
class MobileLibrary {
  const MobileLibrary();

  static final Map<String, bool> _livePhotoCache = {};
  static final Map<String, Future<bool>> _livePhotoInFlight = {};

  Future<List<MediaAsset>> load({
    MediaFilter filter = const MediaFilter(),
    bool refresh = false,
    void Function(List<MediaAsset> batch)? onBatch,
    void Function(LoadProgress progress)? onProgress,
  }) async {
    if (refresh) {
      _livePhotoCache.clear();
      _livePhotoInFlight.clear();
    }
    final permission = Platform.isAndroid
        ? await PhotoManager.requestPermissionExtend(
            requestOption: const PermissionRequestOption(
              androidPermission: AndroidPermission(
                type: RequestType.common,
                mediaLocation: true,
              ),
            ),
          )
        : await PhotoManager.requestPermissionExtend();
    if (!_hasAccess(permission)) {
      throw const LibraryException(
        '没有相册访问权限。请在系统设置中允许读取照片和视频，然后点「读取」。',
        code: LibraryErrorCode.noAlbumPermission,
      );
    }

    final option = FilterOptionGroup(
      imageOption: const FilterOption(needTitle: true),
      videoOption: const FilterOption(needTitle: true),
      createTimeCond: filter.hasDateSpan
          ? DateTimeCond(
              min: filter.startInclusive ?? DateTime.fromMillisecondsSinceEpoch(0),
              max: filter.endInclusive ?? DateTime.now().add(const Duration(days: 3650)),
            )
          : null,
    );

    var albums = await _albumList(option);
    var album = _allAlbum(albums);
    if (album == null) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      albums = await _albumList(option);
      album = _allAlbum(albums);
    }
    if (album == null) return const [];

    var total = 0;
    try {
      total = await album.assetCountAsync;
    } catch (_) {
      total = 0;
    }
    onProgress?.call(LoadProgress(done: 0, total: total));
    final assets = <MediaAsset>[];
    final seen = <String>{};
    const pageSize = 80;
    var page = 0;
    while (page < 100000) {
      final List<AssetEntity> chunk;
      try {
        chunk = await album.getAssetListPaged(page: page, size: pageSize);
      } catch (_) {
        break;
      }
      if (chunk.isEmpty) break;
      final pageItems = <MediaAsset>[];
      var fresh = 0;
      for (final entity in chunk) {
        if (!seen.add(entity.id)) continue;
        fresh++;
        if (entity.type != AssetType.image && entity.type != AssetType.video) continue;
        try {
          final asset = _fromEntity(entity, album.name);
          if (!filter.accepts(asset)) continue;
          assets.add(asset);
          pageItems.add(asset);
        } catch (_) {}
      }
      if (pageItems.isNotEmpty) onBatch?.call(List<MediaAsset>.from(pageItems));
      onProgress?.call(LoadProgress(done: assets.length, total: total > 0 ? total : assets.length));
      if (fresh == 0 || chunk.length < pageSize) break;
      if (total > 0 && assets.length >= total) break;
      page++;
    }
    assets.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return assets;
  }

  Future<List<AssetPathEntity>> _albumList(FilterOptionGroup option) {
    return PhotoManager.getAssetPathList(
      hasAll: true,
      onlyAll: false,
      type: RequestType.common,
      filterOption: option,
    );
  }

  AssetPathEntity? _allAlbum(List<AssetPathEntity> albums) {
    for (final album in albums) {
      if (album.isAll) return album;
    }
    if (albums.isEmpty) return null;
    return albums.first;
  }

  MediaAsset _fromEntity(AssetEntity entity, String albumName) {
    final name = (entity.title == null || entity.title!.trim().isEmpty)
        ? entity.id
        : entity.title!.trim();
    final relative = entity.relativePath?.trim();
    final String filePath;
    if (relative != null && relative.isNotEmpty) {
      filePath = relative.endsWith('/') ? '$relative$name' : '$relative/$name';
    } else {
      filePath = name;
    }
    final kind = entity.type == AssetType.video ? MediaKind.video : MediaKind.image;
    final lat = entity.latitude;
    final lng = entity.longitude;
    GpsInfo? gps;
    if (lat != null && lng != null && !(lat == 0 && lng == 0)) {
      gps = GpsInfo(latitude: lat, longitude: lng);
    }
    final created = entity.createDateTime.millisecondsSinceEpoch <= 0
        ? entity.modifiedDateTime
        : entity.createDateTime;

    return MediaAsset(
      id: entity.id,
      filePath: filePath,
      fileName: name,
      kind: kind,
      mimeType: entity.mimeType,
      width: entity.width > 0 ? entity.width : null,
      height: entity.height > 0 ? entity.height : null,
      rotationDegrees: entity.orientation,
      duration: kind == MediaKind.video ? entity.videoDuration : null,
      createdAt: created,
      modifiedAt: entity.modifiedDateTime,
      albumName: albumName,
      gps: gps,
    );
  }

  Future<MediaAsset> ensureThumbnail(MediaAsset asset) async {
    final known = asset.thumbnailPath;
    if (known != null && known.isNotEmpty && await File(known).exists() && await File(known).length() > 0) {
      if (asset.thumbnailBytes == null || asset.thumbnailBytes!.isEmpty) return asset;
      return asset.copyWith(thumbnailBytes: null, writeThumbnailBytes: true);
    }
    final cached = await ThumbnailCache.existingPath(asset.id);
    if (cached != null) {
      return asset.copyWith(
        thumbnailBytes: null,
        writeThumbnailBytes: true,
        thumbnailPath: cached,
        writeThumbnailPath: true,
      );
    }
    final pending = asset.thumbnailBytes;
    Uint8List? bytes = pending != null && pending.isNotEmpty ? pending : null;
    if (bytes == null) {
      final entity = await AssetEntity.fromId(asset.id);
      if (entity == null) return asset;
      bytes = await entity.thumbnailDataWithSize(
        const ThumbnailSize(480, 480),
        quality: 72,
      );
    }
    if (bytes == null || bytes.isEmpty) return asset;
    final path = await ThumbnailCache.write(asset.id, bytes);
    return asset.copyWith(
      thumbnailBytes: null,
      writeThumbnailBytes: true,
      thumbnailPath: path,
      writeThumbnailPath: true,
    );
  }

  Future<MediaAsset> ensureDetails(MediaAsset asset) async {
    final entity = await AssetEntity.fromId(asset.id);
    if (entity == null) return asset;
    var next = asset;

    if (next.gps == null) {
      try {
        final point = await entity.latlngAsync();
        if (point != null && !(point.latitude == 0 && point.longitude == 0)) {
          next = next.copyWith(
            gps: GpsInfo(latitude: point.latitude, longitude: point.longitude),
            writeGps: true,
          );
        }
      } catch (_) {}
    }

    if (next.fileSizeBytes == null) {
      try {
        final size = await entity.fileSize;
        if (size > 0) next = next.copyWith(fileSizeBytes: size);
      } catch (_) {}
    }

    if (next.kind == MediaKind.image && next.camera.isEmpty) {
      try {
        final file = await entity.originFile ?? await entity.file;
        if (file != null && await file.exists()) {
          final extension = p.extension(file.path);
          final probed = await probeFile(file, extension.isEmpty ? '.jpg' : extension);
          // On iOS, PHAsset already supplies oriented width/height; keeping
          // EXIF orientation here would swap axes a second time.
          final probedCamera = Platform.isIOS && next.width != null && next.height != null
              ? CameraInfo(
                  make: probed.camera.make,
                  model: probed.camera.model,
                  lensMake: probed.camera.lensMake,
                  lensModel: probed.camera.lensModel,
                  focalLengthMm: probed.camera.focalLengthMm,
                  focalLength35mm: probed.camera.focalLength35mm,
                  aperture: probed.camera.aperture,
                  iso: probed.camera.iso,
                  exposureSeconds: probed.camera.exposureSeconds,
                )
              : probed.camera;
          if (!probedCamera.isEmpty || probed.gps != null) {
            next = next.copyWith(
              camera: probedCamera.isEmpty ? next.camera : probedCamera,
              gps: probed.gps ?? next.gps,
              width: next.width ?? probed.width,
              height: next.height ?? probed.height,
              filePath: file.path,
              fileName: pBasename(file.path),
            );
          } else {
            next = next.copyWith(filePath: file.path, fileName: pBasename(file.path));
          }
        }
      } catch (_) {}
    }
    return next;
  }

  Future<String?> materializeOriginal(MediaAsset asset) async {
    final direct = asset.filePath;
    if (direct.isNotEmpty && await File(direct).exists()) return direct;
    final entity = await AssetEntity.fromId(asset.id);
    if (entity == null) return null;
    try {
      final file = asset.kind == MediaKind.video
          ? (await entity.file ?? await entity.originFile)
          : await entity.originFile;
      if (file != null && await file.exists()) return file.path;
    } catch (_) {}
    return null;
  }

  /// Checks whether [asset] is an iOS Live Photo (via PhotoKit subtype) or an
  /// Android Motion Photo (via lightweight XMP / embedded MP4 header probe).
  ///
  /// Results are cached in memory and concurrent probes for the same asset ID
  /// are deduplicated so `BatchPreview` and `ShareSheet` share lookups.
  Future<bool> isLivePhoto(MediaAsset asset) {
    if (asset.kind != MediaKind.image) return Future<bool>.value(false);
    final cached = _livePhotoCache[asset.id];
    if (cached != null) return Future<bool>.value(cached);
    final pending = _livePhotoInFlight[asset.id];
    if (pending != null) return pending;

    final probe = _probeIsLivePhoto(asset).then((result) {
      _livePhotoCache[asset.id] = result;
      return result;
    }).whenComplete(() {
      _livePhotoInFlight.remove(asset.id);
    });
    _livePhotoInFlight[asset.id] = probe;
    return probe;
  }

  Future<bool> _probeIsLivePhoto(MediaAsset asset) async {
    if (Platform.isIOS) {
      final entity = await AssetEntity.fromId(asset.id);
      return entity?.isLivePhoto ?? false;
    }
    if (Platform.isAndroid) {
      final file = await _resolveImageFile(asset);
      if (file == null) return false;
      return (await probeMotionPhoto(file)) != null;
    }
    return false;
  }

  /// Exports or extracts the paired video file for a mobile Live Photo / Motion Photo.
  Future<String?> materializeLivePhotoVideo(MediaAsset asset) async {
    if (asset.kind != MediaKind.image) return null;
    if (Platform.isIOS) {
      final entity = await AssetEntity.fromId(asset.id);
      if (entity == null || !entity.isLivePhoto) return null;
      try {
        final file = await entity.fileWithSubtype ?? await entity.originFileWithSubtype;
        if (file != null && await file.exists()) return file.path;
      } catch (_) {}
      return null;
    }
    if (Platform.isAndroid) {
      final file = await _resolveImageFile(asset);
      if (file == null) return null;
      return extractMotionPhotoVideo(file, cacheKey: asset.id);
    }
    return null;
  }

  Future<File?> _resolveImageFile(MediaAsset asset) async {
    final direct = asset.filePath;
    if (direct.isNotEmpty) {
      final f = File(direct);
      if (await f.exists()) return f;
    }
    final entity = await AssetEntity.fromId(asset.id);
    if (entity == null) return null;
    try {
      final file = await entity.originFile ?? await entity.file;
      if (file != null && await file.exists()) return file;
    } catch (_) {}
    return null;
  }

  /// Android opens the MediaStore item in the gallery.
  /// iOS has no public deep link to one photo, so this opens the Photos app.
  Future<void> reveal(MediaAsset asset) async {
    final entity = await AssetEntity.fromId(asset.id);
    if (Platform.isAndroid) {
      final url = await entity?.getMediaUrl();
      if (url == null || url.isEmpty) {
        throw const LibraryException('相册里找不到这张照片', code: LibraryErrorCode.photoNotFoundInAlbum);
      }
      final mime = entity?.mimeType ?? (asset.kind == MediaKind.video ? 'video/*' : 'image/*');
      await AndroidIntent(
        action: 'action_view',
        data: url,
        type: mime,
        flags: const [1, 268435456],
      ).launch();
      return;
    }
    if (entity == null) {
      throw const LibraryException('相册里找不到这张照片', code: LibraryErrorCode.photoNotFoundInAlbum);
    }
    final opened = await launchUrl(
      Uri.parse('photos-redirect://'),
      mode: LaunchMode.externalApplication,
    );
    if (!opened) throw const LibraryException('打不开相册', code: LibraryErrorCode.cannotOpenAlbum);
  }
}

bool _hasAccess(PermissionState state) {
  return state == PermissionState.authorized || state == PermissionState.limited;
}

String pBasename(String path) {
  final normalized = path.replaceAll('\\', '/');
  final index = normalized.lastIndexOf('/');
  if (index < 0) return path;
  return normalized.substring(index + 1);
}
