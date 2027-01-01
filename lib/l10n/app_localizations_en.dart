// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'LightTable';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get choose => 'Choose';

  @override
  String get back => 'Back';

  @override
  String get export => 'Export';

  @override
  String get today => 'Today';

  @override
  String get unknown => 'Unknown';

  @override
  String get todayTooltip => 'Jump to today';

  @override
  String get sourceLabel => 'Source';

  @override
  String get chooseFolderTooltip => 'Choose folder';

  @override
  String get photoFolderTooltip => 'Photo folder';

  @override
  String get updateLabel => 'Update';

  @override
  String get updateTooltip => 'Rescan folder and update saved list';

  @override
  String get reloadLabel => 'Reload';

  @override
  String get reloadTooltip => 'Reload';

  @override
  String get shareLabel => 'Share';

  @override
  String get shareTooltip => 'Share';

  @override
  String get tapBatchToShare => 'Tap a batch to share';

  @override
  String get shareLimitExceeded =>
      'This stack has over 100 items. Zoom in on the timeline and try again.';

  @override
  String get shareNoPhotos => 'There are no shareable photos in this stack.';

  @override
  String get cannotOpenPhoto => 'Unable to open this photo';

  @override
  String get cannotOpenFolderPicker => 'Unable to open folder picker';

  @override
  String get folderDialogTitle => 'Photo Folder';

  @override
  String get folderDialogBody =>
      'Enter the folder containing your photos. Leave blank to reset to the folder next to the app. Photos and videos in subfolders will also be loaded.';

  @override
  String get rangeAll => 'All';

  @override
  String get rangeDays7 => 'Last 7 Days';

  @override
  String get rangeDays30 => 'Last 30 Days';

  @override
  String get rangeThisYear => 'This Year';

  @override
  String get kindPhotos => 'Photos';

  @override
  String get kindVideos => 'Videos';

  @override
  String get importAllYears => 'Import All';

  @override
  String importRecentYears(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: 'Years',
      one: 'Year',
    );
    return 'Last $years $_temp0';
  }

  @override
  String get importYearsTooltip =>
      'When your library is large, importing only recent years is much faster';

  @override
  String get allYearsOption => 'All';

  @override
  String recentYearsOption(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: 'Years',
      one: 'Year',
    );
    return 'Last $years $_temp0';
  }

  @override
  String get byHour => 'By Hour';

  @override
  String byHours(int count) {
    return 'By ${count}h';
  }

  @override
  String get byDay => 'By Day';

  @override
  String byDays(int count) {
    return 'By ${count}d';
  }

  @override
  String get byWeek => 'By Week';

  @override
  String byWeeks(int count) {
    return 'By ${count}w';
  }

  @override
  String get byMonth => 'By Month';

  @override
  String byMonths(int count) {
    return 'By ${count}mo';
  }

  @override
  String get byYear => 'By Year';

  @override
  String byYears(int count) {
    return 'By ${count}y';
  }

  @override
  String get locateInAlbum => 'Show in Photos';

  @override
  String get locateInFolder => 'Show in Folder';

  @override
  String get previewHintGrid =>
      'Click a photo to view    Long-press or right-click to flip    Click blank or Esc to close';

  @override
  String get previewHintGridMobile =>
      'Tap a photo to view    Long-press to flip    Tap blank or swipe down to close';

  @override
  String get previewHintZoom =>
      'Drag to pan    Pinch or scroll to zoom    Tap around to return';

  @override
  String get previewHintZoomMobile =>
      'Swipe left/right to switch    Two fingers to zoom & pan    Tap outside or swipe down to return';

  @override
  String get previewHintZoomMac =>
      'Arrow keys to switch    Two fingers on trackpad to zoom & pan    Click anywhere or Esc to return';

  @override
  String get previewHintZoomPc =>
      'Arrow keys to switch    Scroll to zoom    Right-drag to pan    Click anywhere or Esc to return';

  @override
  String get previewHintVideoMobile =>
      'Tap to play/pause    Swipe left/right to switch    Two fingers to zoom & pan    Tap outside or swipe down to return';

  @override
  String get previewHintLivePhotoMobile =>
      'Tap to play Live Photo    Swipe left/right to switch    Two fingers to zoom & pan    Tap outside or swipe down to return';

  @override
  String get previewHintVideoMac =>
      'Space to play/pause    Arrow keys to switch    Two fingers on trackpad to zoom & pan    Click anywhere or Esc to return';

  @override
  String get previewHintVideoPc =>
      'Space to play/pause    Arrow keys to switch    Scroll to zoom    Right-drag to pan    Click anywhere or Esc to return';

  @override
  String get livePhotoBadge => 'LIVE';

  @override
  String get videoBadge => 'Video';

  @override
  String videoDuration(String duration) {
    return 'Video  $duration';
  }

  @override
  String get noLocation => 'No Location';

  @override
  String get unknownCameraBody => 'Unknown Camera';

  @override
  String get unknownLens => 'Unknown Lens';

  @override
  String get noExposureInfo => 'No Exposure Info';

  @override
  String get shareCardError => 'Couldn\'t lay out this share card';

  @override
  String get shareMaxThree => 'Up to 3 photos';

  @override
  String get shareFileName => 'LightTable.jpg';

  @override
  String get shareSystemFailed => 'System share sheet couldn\'t open';

  @override
  String get shareHint =>
      'Tap photos below (up to 3) · Swipe left/right to switch style';

  @override
  String get shareTemplatesTitle => 'Templates';

  @override
  String get shareGalleryHint =>
      'Tap photos below (up to 3) · Tap a template to preview';

  @override
  String get shareCategoryPolaroid => 'Polaroid & Desk';

  @override
  String get shareCategoryGallery => 'Gallery & Frames';

  @override
  String get shareCategoryEditorial => 'Film & Print';

  @override
  String get shareCategoryCustom => 'Custom';

  @override
  String get shareAddTemplate => 'New Template';

  @override
  String get shareDelete => 'Delete';

  @override
  String get shareCustomHint =>
      'Pick up to 4 photos: 1st is background, rest go on top';

  @override
  String get shareCustomSaved => 'Template saved';

  @override
  String get shareCustomNeedBackground =>
      'Pick at least 1 photo as background first';

  @override
  String get shareMaxFour => 'Up to 4 photos (1 background + 3 photos)';

  @override
  String get shareBgBadge => 'BG';

  @override
  String get shareBorderStyle => 'Border';

  @override
  String get shareBorderPolaroid => 'Polaroid Border';

  @override
  String get shareBorderThin => 'Thin Border';

  @override
  String get shareBorderNone => 'No Border';

  @override
  String get shareBorderColor => 'Border Color';

  @override
  String get shareThemeColors => 'Theme Colors';

  @override
  String get sharePolaroidBorder => 'Polaroid Border';

  @override
  String get shareBlurBackground => 'Blur Background';

  @override
  String get shareLayoutArrangement => 'Photo Layout';

  @override
  String get shareLayoutLandscapeOverlap => 'Overlap';

  @override
  String get shareLayoutLandscapeRow => 'Side by Side';

  @override
  String get shareLayoutPortraitStagger => 'Staggered';

  @override
  String get shareLayoutPortraitColumn => 'Stacked';

  @override
  String shareCustomTemplateName(int index) {
    return 'Custom $index';
  }

  @override
  String get shareComposing => 'Composing…';

  @override
  String get shareStyleDesk => 'Wood Desk';

  @override
  String get shareStyleBoard => 'Corkboard';

  @override
  String get shareStyleGallery => 'Gallery';

  @override
  String get shareStyleAlbum => 'Album';

  @override
  String get shareStyleFrames => 'Frames';

  @override
  String get shareStyleFilm => 'Film';

  @override
  String get shareStylePolaroid => 'Polaroid';

  @override
  String get shareStyleNewspaper => 'Newspaper';

  @override
  String get shareStyleCollage => 'Collage';

  @override
  String get shareWatermark => 'LightTable';

  @override
  String get shareSettings => 'Settings';

  @override
  String get shareSettingsFont => 'Font';

  @override
  String get shareFontDefault => 'Default';

  @override
  String get shareFontYrdzst => 'YangRenDong ZhuShiTi';

  @override
  String get shareFontZcoolKuaile => 'ZCOOL KuaiLe';

  @override
  String get shareFontZhiMangXing => 'Zhi Mang Xing';

  @override
  String get shareSettingsLanguage => 'Language';

  @override
  String get shareLanguageZh => '中文';

  @override
  String get shareLanguageEn => 'English';

  @override
  String get shareSettingsDateFormat => 'Date Format';

  @override
  String get shareDateSeparator => 'Separator';

  @override
  String get shareDateOrder => 'Order';

  @override
  String get shareDateOrderMdy => 'Month / Day / Year';

  @override
  String get shareDateOrderDmy => 'Day / Month / Year';

  @override
  String get shareDateOrderYmd => 'Year / Month / Day';

  @override
  String get shareDateShowYear => 'Show Year';

  @override
  String get shareShowCity => 'Show City';

  @override
  String get shareShowHolidayStickers => 'Show Holiday Stickers';

  @override
  String get shareAsLivePhoto => 'Share as Live Photo';

  @override
  String shareLivePhotoItem(int index) {
    return 'Photo $index';
  }

  @override
  String get shareLiveIncludeMotion => 'Include Live Photo';

  @override
  String get shareLiveIncludeAudio => 'Include Sound';

  @override
  String get emptySystemAlbum =>
      'No photos in album.\nIf you just granted permission, tap \"Reload\" to try again.';

  @override
  String get emptyMacNoFolder =>
      'No photo folder selected yet.\nTap \"Source\" to choose a folder.';

  @override
  String get emptyNoPhotos => 'No photos found. Tap \"Reload\" to try again.';

  @override
  String emptyFolderPlace(String place) {
    return 'No photos found here:\n$place\nThe system Photos library won\'t be opened directly. Tap \"Source\" to pick another folder, then \"Reload\".';
  }

  @override
  String get scanCountingStart => 'Scanning folder';

  @override
  String scanCountingFiles(int count) {
    return 'Scanning · $count files seen';
  }

  @override
  String get scanLoadingStart => 'Loading';

  @override
  String scanLoadingFound(int count) {
    return 'Loading · $count found';
  }

  @override
  String scanLoadingProgress(int done, int total) {
    return 'Loading $done/$total · Tap to open once finished';
  }

  @override
  String get systemAlbum => 'System Album';

  @override
  String get defaultSourceSuffix => ' (Default)';

  @override
  String errFolderNotFound(String path) {
    return 'Folder not found: $path\nTap \"Source\" to enter a photo folder, or place photos in this directory.';
  }

  @override
  String get errMacReselectHint =>
      ' Tap \"Source\" and select it again in the system dialog.';

  @override
  String errCannotReadFolder(String path, String detail, String hint) {
    return 'Unable to read folder: $path $detail$hint';
  }

  @override
  String get errFileNotFound => 'File not found';

  @override
  String get errCannotRevealFinder => 'Unable to reveal in Finder';

  @override
  String get errCannotOpenFolder => 'Unable to open containing folder';

  @override
  String get errNoBookmarkAuth =>
      'Failed to obtain persistent folder permission.';

  @override
  String get errMacFolderInvalid =>
      'The previously selected folder is no longer available. Tap \"Source\" to choose again.';

  @override
  String get errMacPickFolder => 'Tap \"Source\" to choose a photo folder.';

  @override
  String get errMacFolderDenied =>
      'The system no longer allows access to the previous folder. Tap \"Source\" to choose again.';

  @override
  String get errNoAlbumPermission =>
      'No photo library access. Please allow access to photos and videos in System Settings, then tap \"Reload\".';

  @override
  String get errPhotoNotFoundInAlbum => 'Photo not found in album';

  @override
  String get errCannotOpenAlbum => 'Unable to open album';
}
