import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'LightTable'**
  String get appTitle;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @choose.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get choose;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @export.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get export;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @todayTooltip.
  ///
  /// In en, this message translates to:
  /// **'Jump to today'**
  String get todayTooltip;

  /// No description provided for @sourceLabel.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get sourceLabel;

  /// No description provided for @chooseFolderTooltip.
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get chooseFolderTooltip;

  /// No description provided for @photoFolderTooltip.
  ///
  /// In en, this message translates to:
  /// **'Photo folder'**
  String get photoFolderTooltip;

  /// No description provided for @updateLabel.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get updateLabel;

  /// No description provided for @updateTooltip.
  ///
  /// In en, this message translates to:
  /// **'Rescan folder and update saved list'**
  String get updateTooltip;

  /// No description provided for @reloadLabel.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get reloadLabel;

  /// No description provided for @reloadTooltip.
  ///
  /// In en, this message translates to:
  /// **'Reload'**
  String get reloadTooltip;

  /// No description provided for @shareLabel.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareLabel;

  /// No description provided for @shareTooltip.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareTooltip;

  /// No description provided for @tapBatchToShare.
  ///
  /// In en, this message translates to:
  /// **'Tap a batch to share'**
  String get tapBatchToShare;

  /// No description provided for @shareLimitExceeded.
  ///
  /// In en, this message translates to:
  /// **'This stack has over 100 items. Zoom in on the timeline and try again.'**
  String get shareLimitExceeded;

  /// No description provided for @shareNoPhotos.
  ///
  /// In en, this message translates to:
  /// **'There are no shareable photos in this stack.'**
  String get shareNoPhotos;

  /// No description provided for @cannotOpenPhoto.
  ///
  /// In en, this message translates to:
  /// **'Unable to open this photo'**
  String get cannotOpenPhoto;

  /// No description provided for @cannotOpenFolderPicker.
  ///
  /// In en, this message translates to:
  /// **'Unable to open folder picker'**
  String get cannotOpenFolderPicker;

  /// No description provided for @folderDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Photo Folder'**
  String get folderDialogTitle;

  /// No description provided for @folderDialogBody.
  ///
  /// In en, this message translates to:
  /// **'Enter the folder containing your photos. Leave blank to reset to the folder next to the app. Photos and videos in subfolders will also be loaded.'**
  String get folderDialogBody;

  /// No description provided for @rangeAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get rangeAll;

  /// No description provided for @rangeDays7.
  ///
  /// In en, this message translates to:
  /// **'Last 7 Days'**
  String get rangeDays7;

  /// No description provided for @rangeDays30.
  ///
  /// In en, this message translates to:
  /// **'Last 30 Days'**
  String get rangeDays30;

  /// No description provided for @rangeThisYear.
  ///
  /// In en, this message translates to:
  /// **'This Year'**
  String get rangeThisYear;

  /// No description provided for @kindPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get kindPhotos;

  /// No description provided for @kindVideos.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get kindVideos;

  /// No description provided for @importAllYears.
  ///
  /// In en, this message translates to:
  /// **'Import All'**
  String get importAllYears;

  /// No description provided for @importRecentYears.
  ///
  /// In en, this message translates to:
  /// **'Last {years} {years, plural, =1{Year} other{Years}}'**
  String importRecentYears(int years);

  /// No description provided for @importYearsTooltip.
  ///
  /// In en, this message translates to:
  /// **'When your library is large, importing only recent years is much faster'**
  String get importYearsTooltip;

  /// No description provided for @allYearsOption.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allYearsOption;

  /// No description provided for @recentYearsOption.
  ///
  /// In en, this message translates to:
  /// **'Last {years} {years, plural, =1{Year} other{Years}}'**
  String recentYearsOption(int years);

  /// No description provided for @byHour.
  ///
  /// In en, this message translates to:
  /// **'By Hour'**
  String get byHour;

  /// No description provided for @byHours.
  ///
  /// In en, this message translates to:
  /// **'By {count}h'**
  String byHours(int count);

  /// No description provided for @byDay.
  ///
  /// In en, this message translates to:
  /// **'By Day'**
  String get byDay;

  /// No description provided for @byDays.
  ///
  /// In en, this message translates to:
  /// **'By {count}d'**
  String byDays(int count);

  /// No description provided for @byWeek.
  ///
  /// In en, this message translates to:
  /// **'By Week'**
  String get byWeek;

  /// No description provided for @byWeeks.
  ///
  /// In en, this message translates to:
  /// **'By {count}w'**
  String byWeeks(int count);

  /// No description provided for @byMonth.
  ///
  /// In en, this message translates to:
  /// **'By Month'**
  String get byMonth;

  /// No description provided for @byMonths.
  ///
  /// In en, this message translates to:
  /// **'By {count}mo'**
  String byMonths(int count);

  /// No description provided for @byYear.
  ///
  /// In en, this message translates to:
  /// **'By Year'**
  String get byYear;

  /// No description provided for @byYears.
  ///
  /// In en, this message translates to:
  /// **'By {count}y'**
  String byYears(int count);

  /// No description provided for @locateInAlbum.
  ///
  /// In en, this message translates to:
  /// **'Show in Photos'**
  String get locateInAlbum;

  /// No description provided for @locateInFolder.
  ///
  /// In en, this message translates to:
  /// **'Show in Folder'**
  String get locateInFolder;

  /// No description provided for @previewHintGrid.
  ///
  /// In en, this message translates to:
  /// **'Click a photo to view    Long-press or right-click to flip    Click blank or Esc to close'**
  String get previewHintGrid;

  /// No description provided for @previewHintGridMobile.
  ///
  /// In en, this message translates to:
  /// **'Tap a photo to view    Long-press to flip    Tap blank or swipe down to close'**
  String get previewHintGridMobile;

  /// No description provided for @previewHintZoom.
  ///
  /// In en, this message translates to:
  /// **'Drag to pan    Pinch or scroll to zoom    Tap around to return'**
  String get previewHintZoom;

  /// No description provided for @previewHintZoomMobile.
  ///
  /// In en, this message translates to:
  /// **'Swipe left/right to switch    Two fingers to zoom & pan    Tap outside or swipe down to return'**
  String get previewHintZoomMobile;

  /// No description provided for @previewHintZoomMac.
  ///
  /// In en, this message translates to:
  /// **'Arrow keys to switch    Two fingers on trackpad to zoom & pan    Click anywhere or Esc to return'**
  String get previewHintZoomMac;

  /// No description provided for @previewHintZoomPc.
  ///
  /// In en, this message translates to:
  /// **'Arrow keys to switch    Scroll to zoom    Right-drag to pan    Click anywhere or Esc to return'**
  String get previewHintZoomPc;

  /// No description provided for @previewHintVideoMobile.
  ///
  /// In en, this message translates to:
  /// **'Tap to play/pause    Swipe left/right to switch    Two fingers to zoom & pan    Tap outside or swipe down to return'**
  String get previewHintVideoMobile;

  /// No description provided for @previewHintLivePhotoMobile.
  ///
  /// In en, this message translates to:
  /// **'Tap to play Live Photo    Swipe left/right to switch    Two fingers to zoom & pan    Tap outside or swipe down to return'**
  String get previewHintLivePhotoMobile;

  /// No description provided for @previewHintVideoMac.
  ///
  /// In en, this message translates to:
  /// **'Space to play/pause    Arrow keys to switch    Two fingers on trackpad to zoom & pan    Click anywhere or Esc to return'**
  String get previewHintVideoMac;

  /// No description provided for @previewHintVideoPc.
  ///
  /// In en, this message translates to:
  /// **'Space to play/pause    Arrow keys to switch    Scroll to zoom    Right-drag to pan    Click anywhere or Esc to return'**
  String get previewHintVideoPc;

  /// No description provided for @livePhotoBadge.
  ///
  /// In en, this message translates to:
  /// **'LIVE'**
  String get livePhotoBadge;

  /// No description provided for @videoBadge.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get videoBadge;

  /// No description provided for @videoDuration.
  ///
  /// In en, this message translates to:
  /// **'Video  {duration}'**
  String videoDuration(String duration);

  /// No description provided for @noLocation.
  ///
  /// In en, this message translates to:
  /// **'No Location'**
  String get noLocation;

  /// No description provided for @unknownCameraBody.
  ///
  /// In en, this message translates to:
  /// **'Unknown Camera'**
  String get unknownCameraBody;

  /// No description provided for @unknownLens.
  ///
  /// In en, this message translates to:
  /// **'Unknown Lens'**
  String get unknownLens;

  /// No description provided for @noExposureInfo.
  ///
  /// In en, this message translates to:
  /// **'No Exposure Info'**
  String get noExposureInfo;

  /// No description provided for @shareCardError.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t lay out this share card'**
  String get shareCardError;

  /// No description provided for @shareMaxThree.
  ///
  /// In en, this message translates to:
  /// **'Up to 3 photos'**
  String get shareMaxThree;

  /// No description provided for @shareFileName.
  ///
  /// In en, this message translates to:
  /// **'LightTable.jpg'**
  String get shareFileName;

  /// No description provided for @shareSystemFailed.
  ///
  /// In en, this message translates to:
  /// **'System share sheet couldn\'t open'**
  String get shareSystemFailed;

  /// No description provided for @shareHint.
  ///
  /// In en, this message translates to:
  /// **'Tap photos below (up to 3) · Swipe left/right to switch style'**
  String get shareHint;

  /// No description provided for @shareTemplatesTitle.
  ///
  /// In en, this message translates to:
  /// **'Templates'**
  String get shareTemplatesTitle;

  /// No description provided for @shareGalleryHint.
  ///
  /// In en, this message translates to:
  /// **'Tap photos below (up to 3) · Tap a template to preview'**
  String get shareGalleryHint;

  /// No description provided for @shareCategoryPolaroid.
  ///
  /// In en, this message translates to:
  /// **'Polaroid & Desk'**
  String get shareCategoryPolaroid;

  /// No description provided for @shareCategoryGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery & Frames'**
  String get shareCategoryGallery;

  /// No description provided for @shareCategoryEditorial.
  ///
  /// In en, this message translates to:
  /// **'Film & Print'**
  String get shareCategoryEditorial;

  /// No description provided for @shareCategoryCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get shareCategoryCustom;

  /// No description provided for @shareAddTemplate.
  ///
  /// In en, this message translates to:
  /// **'New Template'**
  String get shareAddTemplate;

  /// No description provided for @shareDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get shareDelete;

  /// No description provided for @shareCustomHint.
  ///
  /// In en, this message translates to:
  /// **'Pick up to 4 photos: 1st is background, rest go on top'**
  String get shareCustomHint;

  /// No description provided for @shareCustomSaved.
  ///
  /// In en, this message translates to:
  /// **'Template saved'**
  String get shareCustomSaved;

  /// No description provided for @shareCustomNeedBackground.
  ///
  /// In en, this message translates to:
  /// **'Pick at least 1 photo as background first'**
  String get shareCustomNeedBackground;

  /// No description provided for @shareMaxFour.
  ///
  /// In en, this message translates to:
  /// **'Up to 4 photos (1 background + 3 photos)'**
  String get shareMaxFour;

  /// No description provided for @shareBgBadge.
  ///
  /// In en, this message translates to:
  /// **'BG'**
  String get shareBgBadge;

  /// No description provided for @shareBorderStyle.
  ///
  /// In en, this message translates to:
  /// **'Border'**
  String get shareBorderStyle;

  /// No description provided for @shareBorderPolaroid.
  ///
  /// In en, this message translates to:
  /// **'Polaroid Border'**
  String get shareBorderPolaroid;

  /// No description provided for @shareBorderThin.
  ///
  /// In en, this message translates to:
  /// **'Thin Border'**
  String get shareBorderThin;

  /// No description provided for @shareBorderNone.
  ///
  /// In en, this message translates to:
  /// **'No Border'**
  String get shareBorderNone;

  /// No description provided for @shareBorderColor.
  ///
  /// In en, this message translates to:
  /// **'Border Color'**
  String get shareBorderColor;

  /// No description provided for @shareThemeColors.
  ///
  /// In en, this message translates to:
  /// **'Theme Colors'**
  String get shareThemeColors;

  /// No description provided for @sharePolaroidBorder.
  ///
  /// In en, this message translates to:
  /// **'Polaroid Border'**
  String get sharePolaroidBorder;

  /// No description provided for @shareBlurBackground.
  ///
  /// In en, this message translates to:
  /// **'Blur Background'**
  String get shareBlurBackground;

  /// No description provided for @shareLayoutArrangement.
  ///
  /// In en, this message translates to:
  /// **'Photo Layout'**
  String get shareLayoutArrangement;

  /// No description provided for @shareLayoutLandscapeOverlap.
  ///
  /// In en, this message translates to:
  /// **'Overlap'**
  String get shareLayoutLandscapeOverlap;

  /// No description provided for @shareLayoutLandscapeRow.
  ///
  /// In en, this message translates to:
  /// **'Side by Side'**
  String get shareLayoutLandscapeRow;

  /// No description provided for @shareLayoutPortraitStagger.
  ///
  /// In en, this message translates to:
  /// **'Staggered'**
  String get shareLayoutPortraitStagger;

  /// No description provided for @shareLayoutPortraitColumn.
  ///
  /// In en, this message translates to:
  /// **'Stacked'**
  String get shareLayoutPortraitColumn;

  /// No description provided for @shareCustomTemplateName.
  ///
  /// In en, this message translates to:
  /// **'Custom {index}'**
  String shareCustomTemplateName(int index);

  /// No description provided for @shareComposing.
  ///
  /// In en, this message translates to:
  /// **'Composing…'**
  String get shareComposing;

  /// No description provided for @shareStyleDesk.
  ///
  /// In en, this message translates to:
  /// **'Wood Desk'**
  String get shareStyleDesk;

  /// No description provided for @shareStyleBoard.
  ///
  /// In en, this message translates to:
  /// **'Corkboard'**
  String get shareStyleBoard;

  /// No description provided for @shareStyleGallery.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get shareStyleGallery;

  /// No description provided for @shareStyleAlbum.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get shareStyleAlbum;

  /// No description provided for @shareStyleFrames.
  ///
  /// In en, this message translates to:
  /// **'Frames'**
  String get shareStyleFrames;

  /// No description provided for @shareStyleFilm.
  ///
  /// In en, this message translates to:
  /// **'Film'**
  String get shareStyleFilm;

  /// No description provided for @shareStylePolaroid.
  ///
  /// In en, this message translates to:
  /// **'Polaroid'**
  String get shareStylePolaroid;

  /// No description provided for @shareStyleNewspaper.
  ///
  /// In en, this message translates to:
  /// **'Newspaper'**
  String get shareStyleNewspaper;

  /// No description provided for @shareStyleCollage.
  ///
  /// In en, this message translates to:
  /// **'Collage'**
  String get shareStyleCollage;

  /// No description provided for @shareWatermark.
  ///
  /// In en, this message translates to:
  /// **'LightTable'**
  String get shareWatermark;

  /// No description provided for @shareSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get shareSettings;

  /// No description provided for @shareSettingsFont.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get shareSettingsFont;

  /// No description provided for @shareFontDefault.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get shareFontDefault;

  /// No description provided for @shareFontYrdzst.
  ///
  /// In en, this message translates to:
  /// **'YangRenDong ZhuShiTi'**
  String get shareFontYrdzst;

  /// No description provided for @shareFontZcoolKuaile.
  ///
  /// In en, this message translates to:
  /// **'ZCOOL KuaiLe'**
  String get shareFontZcoolKuaile;

  /// No description provided for @shareFontZhiMangXing.
  ///
  /// In en, this message translates to:
  /// **'Zhi Mang Xing'**
  String get shareFontZhiMangXing;

  /// No description provided for @shareSettingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get shareSettingsLanguage;

  /// No description provided for @shareLanguageZh.
  ///
  /// In en, this message translates to:
  /// **'中文'**
  String get shareLanguageZh;

  /// No description provided for @shareLanguageEn.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get shareLanguageEn;

  /// No description provided for @shareSettingsDateFormat.
  ///
  /// In en, this message translates to:
  /// **'Date Format'**
  String get shareSettingsDateFormat;

  /// No description provided for @shareDateSeparator.
  ///
  /// In en, this message translates to:
  /// **'Separator'**
  String get shareDateSeparator;

  /// No description provided for @shareDateOrder.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get shareDateOrder;

  /// No description provided for @shareDateOrderMdy.
  ///
  /// In en, this message translates to:
  /// **'Month / Day / Year'**
  String get shareDateOrderMdy;

  /// No description provided for @shareDateOrderDmy.
  ///
  /// In en, this message translates to:
  /// **'Day / Month / Year'**
  String get shareDateOrderDmy;

  /// No description provided for @shareDateOrderYmd.
  ///
  /// In en, this message translates to:
  /// **'Year / Month / Day'**
  String get shareDateOrderYmd;

  /// No description provided for @shareDateShowYear.
  ///
  /// In en, this message translates to:
  /// **'Show Year'**
  String get shareDateShowYear;

  /// No description provided for @shareShowCity.
  ///
  /// In en, this message translates to:
  /// **'Show City'**
  String get shareShowCity;

  /// No description provided for @shareShowHolidayStickers.
  ///
  /// In en, this message translates to:
  /// **'Show Holiday Stickers'**
  String get shareShowHolidayStickers;

  /// No description provided for @shareAsLivePhoto.
  ///
  /// In en, this message translates to:
  /// **'Share as Live Photo'**
  String get shareAsLivePhoto;

  /// No description provided for @shareLivePhotoItem.
  ///
  /// In en, this message translates to:
  /// **'Photo {index}'**
  String shareLivePhotoItem(int index);

  /// No description provided for @shareLiveIncludeMotion.
  ///
  /// In en, this message translates to:
  /// **'Include Live Photo'**
  String get shareLiveIncludeMotion;

  /// No description provided for @shareLiveIncludeAudio.
  ///
  /// In en, this message translates to:
  /// **'Include Sound'**
  String get shareLiveIncludeAudio;

  /// No description provided for @emptySystemAlbum.
  ///
  /// In en, this message translates to:
  /// **'No photos in album.\nIf you just granted permission, tap \"Reload\" to try again.'**
  String get emptySystemAlbum;

  /// No description provided for @emptyMacNoFolder.
  ///
  /// In en, this message translates to:
  /// **'No photo folder selected yet.\nTap \"Source\" to choose a folder.'**
  String get emptyMacNoFolder;

  /// No description provided for @emptyNoPhotos.
  ///
  /// In en, this message translates to:
  /// **'No photos found. Tap \"Reload\" to try again.'**
  String get emptyNoPhotos;

  /// No description provided for @emptyFolderPlace.
  ///
  /// In en, this message translates to:
  /// **'No photos found here:\n{place}\nThe system Photos library won\'t be opened directly. Tap \"Source\" to pick another folder, then \"Reload\".'**
  String emptyFolderPlace(String place);

  /// No description provided for @scanCountingStart.
  ///
  /// In en, this message translates to:
  /// **'Scanning folder'**
  String get scanCountingStart;

  /// No description provided for @scanCountingFiles.
  ///
  /// In en, this message translates to:
  /// **'Scanning · {count} files seen'**
  String scanCountingFiles(int count);

  /// No description provided for @scanLoadingStart.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get scanLoadingStart;

  /// No description provided for @scanLoadingFound.
  ///
  /// In en, this message translates to:
  /// **'Loading · {count} found'**
  String scanLoadingFound(int count);

  /// No description provided for @scanLoadingProgress.
  ///
  /// In en, this message translates to:
  /// **'Loading {done}/{total} · Tap to open once finished'**
  String scanLoadingProgress(int done, int total);

  /// No description provided for @systemAlbum.
  ///
  /// In en, this message translates to:
  /// **'System Album'**
  String get systemAlbum;

  /// No description provided for @defaultSourceSuffix.
  ///
  /// In en, this message translates to:
  /// **' (Default)'**
  String get defaultSourceSuffix;

  /// No description provided for @errFolderNotFound.
  ///
  /// In en, this message translates to:
  /// **'Folder not found: {path}\nTap \"Source\" to enter a photo folder, or place photos in this directory.'**
  String errFolderNotFound(String path);

  /// No description provided for @errMacReselectHint.
  ///
  /// In en, this message translates to:
  /// **' Tap \"Source\" and select it again in the system dialog.'**
  String get errMacReselectHint;

  /// No description provided for @errCannotReadFolder.
  ///
  /// In en, this message translates to:
  /// **'Unable to read folder: {path} {detail}{hint}'**
  String errCannotReadFolder(String path, String detail, String hint);

  /// No description provided for @errFileNotFound.
  ///
  /// In en, this message translates to:
  /// **'File not found'**
  String get errFileNotFound;

  /// No description provided for @errCannotRevealFinder.
  ///
  /// In en, this message translates to:
  /// **'Unable to reveal in Finder'**
  String get errCannotRevealFinder;

  /// No description provided for @errCannotOpenFolder.
  ///
  /// In en, this message translates to:
  /// **'Unable to open containing folder'**
  String get errCannotOpenFolder;

  /// No description provided for @errNoBookmarkAuth.
  ///
  /// In en, this message translates to:
  /// **'Failed to obtain persistent folder permission.'**
  String get errNoBookmarkAuth;

  /// No description provided for @errMacFolderInvalid.
  ///
  /// In en, this message translates to:
  /// **'The previously selected folder is no longer available. Tap \"Source\" to choose again.'**
  String get errMacFolderInvalid;

  /// No description provided for @errMacPickFolder.
  ///
  /// In en, this message translates to:
  /// **'Tap \"Source\" to choose a photo folder.'**
  String get errMacPickFolder;

  /// No description provided for @errMacFolderDenied.
  ///
  /// In en, this message translates to:
  /// **'The system no longer allows access to the previous folder. Tap \"Source\" to choose again.'**
  String get errMacFolderDenied;

  /// No description provided for @errNoAlbumPermission.
  ///
  /// In en, this message translates to:
  /// **'No photo library access. Please allow access to photos and videos in System Settings, then tap \"Reload\".'**
  String get errNoAlbumPermission;

  /// No description provided for @errPhotoNotFoundInAlbum.
  ///
  /// In en, this message translates to:
  /// **'Photo not found in album'**
  String get errPhotoNotFoundInAlbum;

  /// No description provided for @errCannotOpenAlbum.
  ///
  /// In en, this message translates to:
  /// **'Unable to open album'**
  String get errCannotOpenAlbum;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
