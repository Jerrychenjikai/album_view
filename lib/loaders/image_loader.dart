import '../l10n/app_localizations.dart';
import '../models/media_asset.dart';
import '../models/media_filter.dart';

/// How far a folder or album scan has got.
///
/// [total] is 0 while the size is still unknown. [counting] means the loader
/// is only listing files and has not started reading them yet.
class LoadProgress {
  final int done;
  final int total;
  final bool counting;

  const LoadProgress({required this.done, required this.total, this.counting = false});

  double? get fraction {
    if (counting || total <= 0) return null;
    final value = done / total;
    if (value.isNaN) return null;
    return value.clamp(0.0, 1.0);
  }
}

/// The contract implemented by every `{platform}_image_loader.dart`.
///
/// Switch platforms by replacing the import in `lib/main.dart`. The class
/// name stays [PlatformImageLoader], so call sites do not change.
abstract interface class ImageLoader {
  bool get canConfigureFolder;

  /// Desktop: writes shared_preferences key `image_path`.
  /// Empty string clears the key. Windows then falls back to the folder
  /// beside the program. macOS has no silent default: an empty path drops
  /// the saved folder grant, and the next load asks for the system panel.
  /// Mobile: no-op. The system photo library is the only source.
  Future<void> setImagePath(String path);

  /// The stored `image_path`, or null when the key is absent.
  Future<String?> storedImagePath();

  /// Short label of the folder or album currently being read.
  Future<String> describeSource();

  /// Returns every image and video that matches [filter].
  /// Thumbnails may still be empty; call [ensureThumbnail] for those.
  /// [onBatch] is invoked as items are discovered so the timeline can fill
  /// in pieces instead of waiting for the whole library.
  /// [onProgress] reports the scan so the toolbar can show when batches
  /// will become openable.
  /// Desktop: [refresh] false reads the saved list and does not walk the
  /// folder. [refresh] true scans and replaces that list.
  Future<List<MediaAsset>> load({
    MediaFilter filter = const MediaFilter(),
    bool refresh = false,
    void Function(List<MediaAsset> batch)? onBatch,
    void Function(LoadProgress progress)? onProgress,
  });

  Future<MediaAsset> ensureThumbnail(MediaAsset asset);

  /// Fills GPS, camera and file size when the fast listing omitted them.
  Future<MediaAsset> ensureDetails(MediaAsset asset);

  /// Absolute path of the original file, exporting it from the system library
  /// when the listing only had an id. Null when it cannot be read.
  Future<String?> materializeOriginal(MediaAsset asset);

  /// Mobile: checks whether an image asset is a Live Photo (iOS) or Motion Photo (Android).
  /// Desktop: always returns false.
  Future<bool> isLivePhoto(MediaAsset asset);

  /// Mobile: returns a playable local video file path for a Live Photo / Motion Photo,
  /// or null when the asset is not a Live Photo or cannot be exported.
  /// Desktop: always returns null.
  Future<String?> materializeLivePhotoVideo(MediaAsset asset);

  /// Desktop: select the file in Finder or Explorer.
  /// Phone: open this item in the system gallery.
  Future<void> reveal(MediaAsset asset);
}

enum LibraryErrorCode {
  folderNotFound,
  cannotReadFolder,
  fileNotFound,
  cannotRevealFinder,
  cannotOpenFolder,
  noBookmarkAuth,
  macFolderInvalid,
  macPickFolder,
  macFolderDenied,
  noAlbumPermission,
  photoNotFoundInAlbum,
  cannotOpenAlbum,
}

class LibraryException implements Exception {
  final String message;
  final LibraryErrorCode? code;
  final String? path;
  final String? detail;
  final bool includeMacReselectHint;

  const LibraryException(
    this.message, {
    this.code,
    this.path,
    this.detail,
    this.includeMacReselectHint = false,
  });

  String localized(AppLocalizations l10n) {
    return switch (code) {
      LibraryErrorCode.folderNotFound => l10n.errFolderNotFound(path ?? ''),
      LibraryErrorCode.cannotReadFolder => l10n.errCannotReadFolder(
          path ?? '',
          detail ?? '',
          includeMacReselectHint ? l10n.errMacReselectHint : '',
        ),
      LibraryErrorCode.fileNotFound => l10n.errFileNotFound,
      LibraryErrorCode.cannotRevealFinder => l10n.errCannotRevealFinder,
      LibraryErrorCode.cannotOpenFolder => l10n.errCannotOpenFolder,
      LibraryErrorCode.noBookmarkAuth => l10n.errNoBookmarkAuth,
      LibraryErrorCode.macFolderInvalid => l10n.errMacFolderInvalid,
      LibraryErrorCode.macPickFolder => l10n.errMacPickFolder,
      LibraryErrorCode.macFolderDenied => l10n.errMacFolderDenied,
      LibraryErrorCode.noAlbumPermission => l10n.errNoAlbumPermission,
      LibraryErrorCode.photoNotFoundInAlbum => l10n.errPhotoNotFoundInAlbum,
      LibraryErrorCode.cannotOpenAlbum => l10n.errCannotOpenAlbum,
      null => message,
    };
  }

  @override
  String toString() => message;
}

/// Shared preferences key. Do not rename — desktop loaders read this exact key.
const String imagePathPrefsKey = 'image_path';

/// How many recent years the phone library imports. `0` means the whole album.
/// Android and iOS push this into the system query. Desktop ignores it.
const String importYearsPrefsKey = 'import_years';
