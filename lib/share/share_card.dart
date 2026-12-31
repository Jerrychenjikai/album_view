import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../l10n/app_localizations.dart';
import '../models/holiday.dart';
import '../timeline/day_number.dart';
import '../timeline/time_resolution.dart';

part 'custom_share_template.dart';
part 'share_film.dart';
part 'share_layout_slots.dart';
part 'share_live_layers.dart';
part 'share_print.dart';
part 'share_template_spec.dart';
part 'share_templates.dart';

const int sharePhotoLimit = 100;
const int shareThumbnailMaxDimension = 420;
const int sharePreviewMaxDimension = 1728;
const int shareExportMaxDimension = 3456;

/// Logical category for grouping share templates in the template gallery.
enum ShareTemplateCategory {
  polaroid,
  gallery,
  editorial,
  custom;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
        ShareTemplateCategory.polaroid => l10n.shareCategoryPolaroid,
        ShareTemplateCategory.gallery => l10n.shareCategoryGallery,
        ShareTemplateCategory.editorial => l10n.shareCategoryEditorial,
        ShareTemplateCategory.custom => l10n.shareCategoryCustom,
      };
}

final Map<String, ShareTemplateSpec> _customTemplateSpecsById = {};

/// Looks up a built-in or registered custom [ShareTemplateSpec] by [id].
ShareTemplateSpec? shareTemplateSpecById(String id) =>
    _templateSpecsById[id] ?? _customTemplateSpecsById[id];

/// Registers (or updates) a custom template spec so all share rendering
/// pipelines (`composeShareCard*`, `composeShareCardLayers`, `sharePhotoSlots`)
/// can resolve it by `spec.id`.
void registerCustomShareTemplateSpec(ShareTemplateSpec spec) {
  _customTemplateSpecsById[spec.id] = spec;
}

/// Removes a custom template spec from the runtime registry.
void unregisterCustomShareTemplateSpec(String id) {
  _customTemplateSpecsById.remove(id);
}

class ShareStyle {
  final String id;
  final String label;
  final ShareTemplateCategory category;

  const ShareStyle(this.id, this.label, this.category);

  ShareTemplateSpec? get spec => shareTemplateSpecById(id);

  bool get isPortrait => spec?.isPortrait ?? false;

  double get aspectRatio => spec?.aspectRatio ?? (3 / 2);

  String localizedLabel(AppLocalizations l10n) {
    return switch (id) {
      'desk' => l10n.shareStyleDesk,
      'board' => l10n.shareStyleBoard,
      'gallery' => l10n.shareStyleGallery,
      'album' => l10n.shareStyleAlbum,
      'frames' => l10n.shareStyleFrames,
      'film' => l10n.shareStyleFilm,
      'polaroid' => l10n.shareStylePolaroid,
      'newspaper' => l10n.shareStyleNewspaper,
      'collage' => l10n.shareStyleCollage,
      _ => label,
    };
  }
}

/// A category row in the share template gallery.
class ShareTemplateGroup {
  final ShareTemplateCategory category;
  final List<ShareStyle> styles;

  const ShareTemplateGroup({required this.category, required this.styles});
}

/// Flat list of all share styles (derived from [shareTemplateSpecs]).
final List<ShareStyle> shareStyles = [
  for (final spec in shareTemplateSpecs) ShareStyle(spec.id, spec.defaultLabel, spec.category),
];

/// Share styles grouped by [ShareTemplateCategory] for the template gallery
/// (built-in categories plus optional saved custom templates).
List<ShareTemplateGroup> buildShareTemplateGroups([List<ShareStyle> customStyles = const []]) {
  return [
    for (final category in ShareTemplateCategory.values)
      if (category == ShareTemplateCategory.custom)
        ShareTemplateGroup(category: category, styles: List<ShareStyle>.from(customStyles))
      else if (shareStyles.any((style) => style.category == category))
        ShareTemplateGroup(
          category: category,
          styles: [
            for (final style in shareStyles)
              if (style.category == category) style,
          ],
        ),
  ];
}

/// Built-in share styles grouped by [ShareTemplateCategory] (including the
/// empty Custom shelf).
final List<ShareTemplateGroup> shareTemplateGroups = buildShareTemplateGroups();

/// Font options for date and location captions on exported Polaroid borders.
enum ShareCaptionFont {
  standard,
  yrdzst,
  zcoolKuaile,
  zhiMangXing;

  String? get fontFamily => switch (this) {
        ShareCaptionFont.standard => null,
        ShareCaptionFont.yrdzst => 'YRDZST',
        ShareCaptionFont.zcoolKuaile => 'ZCOOLKuaiLe',
        ShareCaptionFont.zhiMangXing => 'ZhiMangXing',
      };

  String localizedLabel(AppLocalizations l10n) => switch (this) {
        ShareCaptionFont.standard => l10n.shareFontDefault,
        ShareCaptionFont.yrdzst => l10n.shareFontYrdzst,
        ShareCaptionFont.zcoolKuaile => l10n.shareFontZcoolKuaile,
        ShareCaptionFont.zhiMangXing => l10n.shareFontZhiMangXing,
      };
}

/// Separator style for dates on exported Polaroid borders.
enum ShareDateSeparator {
  named,
  dash,
  dot,
}

/// Component order for English dates on exported Polaroid borders.
enum ShareDateOrder {
  mdy,
  dmy,
  ymd,
}

/// Configurable date format for exported Polaroid borders.
class ShareDateFormat {
  final ShareDateSeparator separator;
  final ShareDateOrder order;
  final bool showYear;

  const ShareDateFormat({
    this.separator = ShareDateSeparator.named,
    this.order = ShareDateOrder.mdy,
    this.showYear = true,
  });

  ShareDateFormat copyWith({
    ShareDateSeparator? separator,
    ShareDateOrder? order,
    bool? showYear,
  }) {
    return ShareDateFormat(
      separator: separator ?? this.separator,
      order: order ?? this.order,
      showYear: showYear ?? this.showYear,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ShareDateFormat &&
          separator == other.separator &&
          order == other.order &&
          showYear == other.showYear;

  @override
  int get hashCode => Object.hash(separator, order, showYear);
}

final Map<String, ui.Image> _backgrounds = {};
final Map<String, ui.Image> _holidayStickers = {};

class _ShareSticker {
  final ui.Image image;
  final ui.Image? secondImage;
  final String seed;

  const _ShareSticker({required this.image, this.secondImage, required this.seed});
}

class _ShareCaption {
  final String time;
  final String location;
  final String? fontFamily;

  const _ShareCaption({this.time = '', this.location = '', this.fontFamily});

  bool get isEmpty => time.isEmpty && location.isEmpty;
}

/// Formats the date label printed on the Polaroid border in a share card.
String sharePolaroidTimeLabel(
  DateTime? date, {
  String languageCode = 'zh',
  ShareDateFormat dateFormat = const ShareDateFormat(),
}) {
  if (date == null) return '';
  final local = date.toLocal();
  final y = '${local.year}';
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');

  if (languageCode == 'zh') {
    return switch (dateFormat.separator) {
      ShareDateSeparator.named => dateFormat.showYear
          ? '${local.year}年${local.month}月${local.day}日'
          : '${local.month}月${local.day}日',
      ShareDateSeparator.dash => dateFormat.showYear ? '$y-$m-$d' : '$m-$d',
      ShareDateSeparator.dot => dateFormat.showYear ? '$y.$m.$d' : '$m.$d',
    };
  }

  if (dateFormat.separator == ShareDateSeparator.named) {
    final mon = enMonthName(local.month);
    return switch (dateFormat.order) {
      ShareDateOrder.mdy => dateFormat.showYear ? '$mon ${local.day}, $y' : '$mon ${local.day}',
      ShareDateOrder.dmy => dateFormat.showYear ? '${local.day} $mon $y' : '${local.day} $mon',
      ShareDateOrder.ymd => dateFormat.showYear ? '$y $mon ${local.day}' : '$mon ${local.day}',
    };
  }

  final sep = dateFormat.separator == ShareDateSeparator.dash ? '-' : '.';
  return switch (dateFormat.order) {
    ShareDateOrder.mdy => dateFormat.showYear ? '$m$sep$d$sep$y' : '$m$sep$d',
    ShareDateOrder.dmy => dateFormat.showYear ? '$d$sep$m$sep$y' : '$d$sep$m',
    ShareDateOrder.ymd => dateFormat.showYear ? '$y$sep$m$sep$d' : '$m$sep$d',
  };
}

Future<ui.Image?> _loadHolidaySticker(String assetPath) async {
  final cached = _holidayStickers[assetPath];
  if (cached != null) return cached;
  try {
    final data = await rootBundle.load(assetPath);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    codec.dispose();
    _holidayStickers[assetPath] = frame.image;
    return frame.image;
  } catch (_) {
    return null;
  }
}

Future<ui.Image> _background(String asset) async {
  final cached = _backgrounds[asset];
  if (cached != null) return cached;
  final data = await rootBundle.load(asset);
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  final frame = await codec.getNextFrame();
  codec.dispose();
  _backgrounds[asset] = frame.image;
  return frame.image;
}

Future<ui.Image?> _decode(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  } catch (_) {
    return null;
  }
}

List<double> _saturation(double s) {
  const r = 0.2126;
  const g = 0.7152;
  const b = 0.0722;
  final sr = (1 - s) * r;
  final sg = (1 - s) * g;
  final sb = (1 - s) * b;
  return [
    sr + s, sg, sb, 0, 0,
    sr, sg + s, sb, 0, 0,
    sr, sg, sb + s, 0, 0,
    0, 0, 0, 1, 0,
  ];
}

List<int> _occupiedSpots(int count) {
  if (count <= 0) return const [];
  if (count == 1) return const [1];
  if (count == 2) return const [0, 1];
  return const [0, 1, 2];
}

/// Resolves the holiday sticker asset path (100%, no probability) for a single
/// photo in a share card, or null if [date] does not fall on any holiday.
String? shareHolidayStickerPath(DateTime? date, {required String seed}) {
  if (date == null) return null;
  final holiday = HolidayRegistry.findHolidayForDate(date);
  if (holiday == null) return null;
  final variant = holiday.variantForSeed(seed);
  return holiday.assetPath(variant);
}

Future<_ShareSticker?> _loadShareSticker(DateTime? date, {required String seed}) async {
  if (date == null) return null;
  final holiday = HolidayRegistry.findHolidayForDate(date);
  if (holiday == null) return null;
  final variant = holiday.variantForSeed(seed);
  final primary = await _loadHolidaySticker(holiday.assetPath(variant));
  if (primary == null) return null;
  ui.Image? secondary;
  if (holiday.stickerCount > 1) {
    final secondVariant = (variant % holiday.stickerCount) + 1;
    secondary = await _loadHolidaySticker(holiday.assetPath(secondVariant));
  }
  return _ShareSticker(image: primary, secondImage: secondary, seed: seed);
}

Future<ui.Image> _composeShareCardImage(
  List<Uint8List> photos, {
  required String styleId,
  required String watermark,
  List<DateTime?>? photoDates,
  List<String?>? photoLocations,
  List<String>? photoSeeds,
  String languageCode = 'zh',
  ShareCaptionFont captionFont = ShareCaptionFont.standard,
  ShareDateFormat dateFormat = const ShareDateFormat(),
  bool showHolidayStickers = true,
  int? maxDimension,
}) async {
  final spec = shareTemplateSpecById(styleId);
  if (spec == null) throw StateError('还没有这个风格');
  final rendered = await _renderShareTemplateStages(
    photos,
    spec: spec,
    livePhotoIndices: const {},
    watermark: watermark,
    photoDates: photoDates,
    photoLocations: photoLocations,
    photoSeeds: photoSeeds,
    languageCode: languageCode,
    captionFont: captionFont,
    dateFormat: dateFormat,
    showHolidayStickers: showHolidayStickers,
    maxDimension: maxDimension,
  );
  return rendered.stageImages.first;
}

/// Draws up to three prints on the chosen share background at full resolution
/// (or bounded by [maxDimension] when provided) and encodes as JPEG.
Future<Uint8List> composeShareCard(
  List<Uint8List> photos, {
  String styleId = 'desk',
  String watermark = '光桌｜LightTable',
  List<DateTime?>? photoDates,
  List<String?>? photoLocations,
  List<String>? photoSeeds,
  String languageCode = 'zh',
  ShareCaptionFont captionFont = ShareCaptionFont.standard,
  ShareDateFormat dateFormat = const ShareDateFormat(),
  bool showHolidayStickers = true,
  int? maxDimension,
}) async {
  final out = await _composeShareCardImage(
    photos,
    styleId: styleId,
    watermark: watermark,
    photoDates: photoDates,
    photoLocations: photoLocations,
    photoSeeds: photoSeeds,
    languageCode: languageCode,
    captionFont: captionFont,
    dateFormat: dateFormat,
    showHolidayStickers: showHolidayStickers,
    maxDimension: maxDimension,
  );
  final raw = await out.toByteData(format: ui.ImageByteFormat.rawRgba);
  final width = out.width;
  final height = out.height;
  out.dispose();
  if (raw == null) return Uint8List(0);
  final tight = Uint8List(width * height * 4);
  tight.setRange(0, tight.length, raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes));
  return Uint8List.fromList(
    img.encodeJpg(
      img.Image.fromBytes(
        width: width,
        height: height,
        bytes: tight.buffer,
        numChannels: 4,
        order: img.ChannelOrder.rgba,
      ),
      quality: 88,
    ),
  );
}

Future<Uint8List> _composeShareCardPng(
  List<Uint8List> photos, {
  required String styleId,
  required String watermark,
  List<DateTime?>? photoDates,
  List<String?>? photoLocations,
  List<String>? photoSeeds,
  String languageCode = 'zh',
  ShareCaptionFont captionFont = ShareCaptionFont.standard,
  ShareDateFormat dateFormat = const ShareDateFormat(),
  bool showHolidayStickers = true,
  required int maxDimension,
}) async {
  final out = await _composeShareCardImage(
    photos,
    styleId: styleId,
    watermark: watermark,
    photoDates: photoDates,
    photoLocations: photoLocations,
    photoSeeds: photoSeeds,
    languageCode: languageCode,
    captionFont: captionFont,
    dateFormat: dateFormat,
    showHolidayStickers: showHolidayStickers,
    maxDimension: maxDimension,
  );
  final png = await out.toByteData(format: ui.ImageByteFormat.png);
  out.dispose();
  if (png == null) return Uint8List(0);
  return png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
}

/// Renders a fast low-resolution thumbnail of the share card (bounded by
/// [maxDimension] pixels on its longest edge) for instant swipe transitions.
Future<Uint8List> composeShareCardThumbnail(
  List<Uint8List> photos, {
  String styleId = 'desk',
  String watermark = '光桌｜LightTable',
  List<DateTime?>? photoDates,
  List<String?>? photoLocations,
  List<String>? photoSeeds,
  String languageCode = 'zh',
  ShareCaptionFont captionFont = ShareCaptionFont.standard,
  ShareDateFormat dateFormat = const ShareDateFormat(),
  bool showHolidayStickers = true,
  int maxDimension = shareThumbnailMaxDimension,
}) =>
    _composeShareCardPng(
      photos,
      styleId: styleId,
      watermark: watermark,
      photoDates: photoDates,
      photoLocations: photoLocations,
      photoSeeds: photoSeeds,
      languageCode: languageCode,
      captionFont: captionFont,
      dateFormat: dateFormat,
      showHolidayStickers: showHolidayStickers,
      maxDimension: maxDimension,
    );

/// Renders a medium-resolution on-screen preview of the share card (bounded by
/// [maxDimension] = 1728px).
Future<Uint8List> composeShareCardPreview(
  List<Uint8List> photos, {
  String styleId = 'desk',
  String watermark = '光桌｜LightTable',
  List<DateTime?>? photoDates,
  List<String?>? photoLocations,
  List<String>? photoSeeds,
  String languageCode = 'zh',
  ShareCaptionFont captionFont = ShareCaptionFont.standard,
  ShareDateFormat dateFormat = const ShareDateFormat(),
  bool showHolidayStickers = true,
  int maxDimension = sharePreviewMaxDimension,
}) =>
    _composeShareCardPng(
      photos,
      styleId: styleId,
      watermark: watermark,
      photoDates: photoDates,
      photoLocations: photoLocations,
      photoSeeds: photoSeeds,
      languageCode: languageCode,
      captionFont: captionFont,
      dateFormat: dateFormat,
      showHolidayStickers: showHolidayStickers,
      maxDimension: maxDimension,
    );
