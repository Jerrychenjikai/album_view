part of 'share_card.dart';

/// Border style choices for custom share templates.
enum CustomShareBorderStyle {
  polaroid,
  thin,
  none;

  bool get isPolaroid => this == CustomShareBorderStyle.polaroid;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
        CustomShareBorderStyle.polaroid => l10n.shareBorderPolaroid,
        CustomShareBorderStyle.thin => l10n.shareBorderThin,
        CustomShareBorderStyle.none => l10n.shareBorderNone,
      };

  static CustomShareBorderStyle fromName(String? raw) {
    for (final value in CustomShareBorderStyle.values) {
      if (value.name == raw) return value;
    }
    return CustomShareBorderStyle.polaroid;
  }
}

const double _customThinBorderFrac = 0.022;

/// Arrangement presets for custom share templates, keyed by background orientation.
enum CustomShareLayoutArrangement {
  landscapeOverlap,
  landscapeRow,
  portraitStagger,
  portraitColumn;

  bool get isLandscape =>
      this == CustomShareLayoutArrangement.landscapeOverlap ||
      this == CustomShareLayoutArrangement.landscapeRow;

  String get iconAsset => switch (this) {
        CustomShareLayoutArrangement.landscapeOverlap => 'assets/share_layouts/landscape_overlap.png',
        CustomShareLayoutArrangement.landscapeRow => 'assets/share_layouts/landscape_row.png',
        CustomShareLayoutArrangement.portraitStagger => 'assets/share_layouts/portrait_stagger.png',
        CustomShareLayoutArrangement.portraitColumn => 'assets/share_layouts/portrait_column.png',
      };

  String localizedLabel(AppLocalizations l10n) => switch (this) {
        CustomShareLayoutArrangement.landscapeOverlap => l10n.shareLayoutLandscapeOverlap,
        CustomShareLayoutArrangement.landscapeRow => l10n.shareLayoutLandscapeRow,
        CustomShareLayoutArrangement.portraitStagger => l10n.shareLayoutPortraitStagger,
        CustomShareLayoutArrangement.portraitColumn => l10n.shareLayoutPortraitColumn,
      };

  static List<CustomShareLayoutArrangement> optionsFor({required bool isLandscape}) => isLandscape
      ? const [CustomShareLayoutArrangement.landscapeOverlap, CustomShareLayoutArrangement.landscapeRow]
      : const [CustomShareLayoutArrangement.portraitStagger, CustomShareLayoutArrangement.portraitColumn];

  static CustomShareLayoutArrangement defaultFor({required bool isLandscape}) =>
      isLandscape ? CustomShareLayoutArrangement.landscapeOverlap : CustomShareLayoutArrangement.portraitStagger;

  static CustomShareLayoutArrangement fromName(String? raw, {required bool isLandscape}) {
    for (final value in CustomShareLayoutArrangement.values) {
      if (value.name == raw) return value;
    }
    return defaultFor(isLandscape: isLandscape);
  }
}

class _RawCustomCard {
  final int photoIndex;
  final double cx;
  final double cy;
  final double w;
  final double h;
  final double rot;
  final bool mark;

  const _RawCustomCard({
    required this.photoIndex,
    required this.cx,
    required this.cy,
    required this.w,
    required this.h,
    this.rot = 0,
    this.mark = false,
  });
}

/// Computes the axis-aligned minimal bounding rectangle enclosing all 4 rotated
/// corners of every card in [cards].
Rect _customCardsMinimalBounds(List<_RawCustomCard> cards) {
  var minX = double.infinity;
  var maxX = double.negativeInfinity;
  var minY = double.infinity;
  var maxY = double.negativeInfinity;
  for (final card in cards) {
    final hw = card.w / 2;
    final hh = card.h / 2;
    final cosR = math.cos(card.rot);
    final sinR = math.sin(card.rot);
    for (final corner in [(-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh)]) {
      final wx = card.cx + corner.$1 * cosR - corner.$2 * sinR;
      final wy = card.cy + corner.$1 * sinR + corner.$2 * cosR;
      if (wx < minX) minX = wx;
      if (wx > maxX) maxX = wx;
      if (wy < minY) minY = wy;
      if (wy > maxY) maxY = wy;
    }
  }
  return Rect.fromLTRB(minX, minY, maxX, maxY);
}

List<_RawCustomCard> _canonicalCustomCards(
  CustomShareLayoutArrangement arrangement,
  int count, {
  required bool hasPolaroidBorder,
}) {
  final uprightH = hasPolaroidBorder ? 1.22 : 1.18;
  final colH = hasPolaroidBorder ? 1.22 : 0.80;
  return switch (arrangement) {
    CustomShareLayoutArrangement.landscapeOverlap => switch (count) {
        1 => [_RawCustomCard(photoIndex: 0, cx: 0, cy: 0, w: 1.0, h: uprightH, rot: -0.035, mark: true)],
        2 => [
            _RawCustomCard(photoIndex: 0, cx: -0.44, cy: 0.04, w: 1.0, h: uprightH, rot: -0.085),
            _RawCustomCard(photoIndex: 1, cx: 0.44, cy: -0.03, w: 1.0, h: uprightH, rot: 0.075, mark: true),
          ],
        _ => [
            _RawCustomCard(photoIndex: 0, cx: -0.78, cy: 0.08, w: 0.94, h: 0.94 * uprightH, rot: -0.105),
            _RawCustomCard(photoIndex: 2, cx: 0.78, cy: 0.07, w: 0.94, h: 0.94 * uprightH, rot: 0.095),
            _RawCustomCard(photoIndex: 1, cx: 0.0, cy: -0.06, w: 1.04, h: 1.04 * uprightH, rot: 0.018, mark: true),
          ],
      },
    CustomShareLayoutArrangement.landscapeRow => () {
        const gap = 0.10;
        const step = 1.0 + gap;
        return switch (count) {
          1 => [_RawCustomCard(photoIndex: 0, cx: 0, cy: 0, w: 1.0, h: uprightH, mark: true)],
          2 => [
              _RawCustomCard(photoIndex: 0, cx: -step / 2, cy: 0, w: 1.0, h: uprightH),
              _RawCustomCard(photoIndex: 1, cx: step / 2, cy: 0, w: 1.0, h: uprightH, mark: true),
            ],
          _ => [
              _RawCustomCard(photoIndex: 0, cx: -step, cy: 0, w: 1.0, h: uprightH),
              _RawCustomCard(photoIndex: 1, cx: 0, cy: 0, w: 1.0, h: uprightH, mark: true),
              _RawCustomCard(photoIndex: 2, cx: step, cy: 0, w: 1.0, h: uprightH),
            ],
        };
      }(),
    CustomShareLayoutArrangement.portraitStagger => switch (count) {
        1 => [_RawCustomCard(photoIndex: 0, cx: 0, cy: 0, w: 1.0, h: uprightH, rot: -0.04, mark: true)],
        2 => [
            _RawCustomCard(photoIndex: 1, cx: 0.36, cy: 0.46, w: 1.0, h: uprightH, rot: 0.07),
            _RawCustomCard(photoIndex: 0, cx: -0.34, cy: -0.44, w: 1.0, h: uprightH, rot: -0.06, mark: true),
          ],
        _ => [
            _RawCustomCard(photoIndex: 2, cx: -0.30, cy: 0.86, w: 1.0, h: uprightH, rot: -0.07),
            _RawCustomCard(photoIndex: 1, cx: 0.42, cy: 0.02, w: 0.96, h: 0.96 * uprightH, rot: 0.09),
            _RawCustomCard(photoIndex: 0, cx: -0.30, cy: -0.82, w: 0.98, h: 0.98 * uprightH, rot: -0.06, mark: true),
          ],
      },
    CustomShareLayoutArrangement.portraitColumn => () {
        final gap = colH * 0.09;
        final step = colH + gap;
        return switch (count) {
          1 => [_RawCustomCard(photoIndex: 0, cx: 0, cy: 0, w: 1.0, h: colH, mark: true)],
          2 => [
              _RawCustomCard(photoIndex: 0, cx: 0, cy: -step / 2, w: 1.0, h: colH),
              _RawCustomCard(photoIndex: 1, cx: 0, cy: step / 2, w: 1.0, h: colH, mark: true),
            ],
          _ => [
              _RawCustomCard(photoIndex: 0, cx: 0, cy: -step, w: 1.0, h: colH),
              _RawCustomCard(photoIndex: 1, cx: 0, cy: 0, w: 1.0, h: colH, mark: true),
              _RawCustomCard(photoIndex: 2, cx: 0, cy: step, w: 1.0, h: colH),
            ],
        };
      }(),
  };
}

/// Builds 1/2/3-photo layouts for a custom template by computing the minimal
/// bounding rectangle of each arrangement and scaling + centering it to
/// maximize coverage inside `([cw], [ch])` with a safe margin.
List<List<ShareTemplateSlot>> buildCustomShareLayouts({
  required double cw,
  required double ch,
  required CustomShareLayoutArrangement arrangement,
  required CustomShareBorderStyle borderStyle,
  required SharePolaroidStyle polaroidStyle,
  double marginFrac = 0.06,
}) {
  final hasPolaroidBorder = borderStyle.isPolaroid;
  final availW = cw * (1 - 2 * marginFrac);
  final availH = ch * (1 - 2 * marginFrac);
  return [
    for (var count = 1; count <= 3; count++)
      () {
        final raw = _canonicalCustomCards(
          arrangement,
          count,
          hasPolaroidBorder: hasPolaroidBorder,
        );
        final bounds = _customCardsMinimalBounds(raw);
        final scale = math.min(availW / bounds.width, availH / bounds.height);
        final bCenter = bounds.center;
        return [
          for (final card in raw)
            () {
              final worldCx = cw / 2 + (card.cx - bCenter.dx) * scale;
              final worldCy = ch / 2 + (card.cy - bCenter.dy) * scale;
              final worldW = card.w * scale;
              final worldH = card.h * scale;
              if (hasPolaroidBorder) {
                return _makePolaroidSlot(
                  photoIndex: card.photoIndex,
                  cardCenterX: worldCx / cw,
                  cardCenterY: worldCy / ch,
                  widthFrac: worldW / cw,
                  rotation: card.rot,
                  cw: cw,
                  ch: ch,
                  polaroidStyle: polaroidStyle,
                  showWatermark: card.mark,
                );
              }
              final inset = borderStyle == CustomShareBorderStyle.thin
                  ? math.min(worldW, worldH) * _customThinBorderFrac
                  : 0.0;
              return ShareTemplateSlot(
                photoIndex: card.photoIndex,
                showWatermark: card.mark,
                quad: _rotatedRectQuad(
                  cx: worldCx,
                  cy: worldCy,
                  w: worldW - inset * 2,
                  h: worldH - inset * 2,
                  rot: card.rot,
                  cw: cw,
                  ch: ch,
                ),
              );
            }(),
        ];
      }(),
  ];
}

void _paintCustomThinBorder(
  Canvas canvas,
  double cw,
  double ch,
  ShareTemplateSlot slot,
  ShareTemplateSpec spec,
  String watermark,
) {
  final pts = [for (final pt in slot.quad) Offset(pt.dx * cw, pt.dy * ch)];
  final tl = pts[0];
  final tr = pts[1];
  final br = pts[2];
  final bl = pts[3];
  final center = (tl + tr + br + bl) / 4.0;
  final topEdge = tr - tl;
  final leftEdge = bl - tl;
  final winW = (topEdge.distance + (br - bl).distance) / 2.0;
  final winH = (leftEdge.distance + (br - tr).distance) / 2.0;
  final rot = math.atan2(topEdge.dy, topEdge.dx);
  final border = math.min(winW, winH) * (_customThinBorderFrac / (1 - _customThinBorderFrac * 2));
  final outerW = winW + border * 2;
  final outerH = winH + border * 2;
  final rect = Rect.fromCenter(center: Offset.zero, width: outerW, height: outerH);

  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(rot);
  canvas.drawRect(
    rect.shift(Offset(0, border * 0.45)),
    Paint()
      ..color = const Color(0x45120E0A)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, (border * 0.9).clamp(4.0, 24.0)),
  );
  canvas.drawRect(
    rect,
    Paint()..color = spec.polaroidStyle?.frame ?? const Color(defaultCustomBorderColorValue),
  );
  canvas.restore();
}

const int defaultCustomBorderColorValue = 0xFFF7F5F0;

Color _inkForBorderColor(Color borderColor) =>
    borderColor.computeLuminance() > 0.42 ? const Color(0xFF4A3424) : const Color(0xFFF3EFE4);

SharePolaroidStyle _polaroidStyleForBorderColor(Color borderColor) => SharePolaroidStyle(
      frame: borderColor,
      ink: _inkForBorderColor(borderColor),
    );

/// Serializable user-created custom share template that compiles directly into
/// a [ShareTemplateSpec].
class CustomShareTemplate {
  final String id;
  final String name;
  final String backgroundPath;
  final double canvasWidth;
  final double canvasHeight;
  final CustomShareBorderStyle borderStyle;
  final int borderColorValue;
  final double blurStrength;
  final CustomShareLayoutArrangement arrangement;

  const CustomShareTemplate({
    required this.id,
    required this.name,
    required this.backgroundPath,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.borderStyle,
    this.borderColorValue = defaultCustomBorderColorValue,
    required this.blurStrength,
    required this.arrangement,
  });

  bool get isLandscape => canvasWidth >= canvasHeight;

  bool get hasPolaroidBorder => borderStyle.isPolaroid;

  Color get borderColor => Color(borderColorValue);

  bool get blurBackground => blurStrength > 0.001;

  CustomShareTemplate copyWith({
    String? name,
    String? backgroundPath,
    double? canvasWidth,
    double? canvasHeight,
    CustomShareBorderStyle? borderStyle,
    int? borderColorValue,
    double? blurStrength,
    CustomShareLayoutArrangement? arrangement,
  }) {
    return CustomShareTemplate(
      id: id,
      name: name ?? this.name,
      backgroundPath: backgroundPath ?? this.backgroundPath,
      canvasWidth: canvasWidth ?? this.canvasWidth,
      canvasHeight: canvasHeight ?? this.canvasHeight,
      borderStyle: borderStyle ?? this.borderStyle,
      borderColorValue: borderColorValue ?? this.borderColorValue,
      blurStrength: (blurStrength ?? this.blurStrength).clamp(0.0, 1.0),
      arrangement: arrangement ?? this.arrangement,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'backgroundPath': backgroundPath,
        'canvasWidth': canvasWidth,
        'canvasHeight': canvasHeight,
        'borderStyle': borderStyle.name,
        'borderColor': borderColorValue,
        'blurStrength': blurStrength,
        'arrangement': arrangement.name,
      };

  factory CustomShareTemplate.fromJson(Map<String, Object?> json) {
    final cw = (json['canvasWidth'] as num?)?.toDouble() ?? 3456.0;
    final ch = (json['canvasHeight'] as num?)?.toDouble() ?? 2304.0;
    final rawStrength = json['blurStrength'];
    final blurStrength = rawStrength is num ? rawStrength.toDouble().clamp(0.0, 1.0) : 0.0;
    final rawColor = json['borderColor'];
    final borderColorValue = rawColor is int ? rawColor : defaultCustomBorderColorValue;
    return CustomShareTemplate(
      id: (json['id'] as String?) ?? 'custom_${DateTime.now().millisecondsSinceEpoch}',
      name: (json['name'] as String?) ?? 'Custom',
      backgroundPath: (json['backgroundPath'] as String?) ?? '',
      canvasWidth: cw,
      canvasHeight: ch,
      borderStyle: CustomShareBorderStyle.fromName(json['borderStyle'] as String?),
      borderColorValue: borderColorValue,
      blurStrength: blurStrength,
      arrangement: CustomShareLayoutArrangement.fromName(
        json['arrangement'] as String?,
        isLandscape: cw >= ch,
      ),
    );
  }

  /// Compiles this custom template into a [ShareTemplateSpec] usable by the
  /// unified share rendering, Live Photo, and export pipelines.
  ShareTemplateSpec toSpec({
    Uint8List? backgroundBytesOverride,
    bool bypassBlurCache = false,
  }) {
    final normalized = _normalizeCustomCanvasSize(canvasWidth, canvasHeight);
    final effectiveArrangement = arrangement.isLandscape == (normalized.width >= normalized.height)
        ? arrangement
        : CustomShareLayoutArrangement.defaultFor(isLandscape: normalized.width >= normalized.height);
    final pStyle = _polaroidStyleForBorderColor(borderColor);
    return ShareTemplateSpec(
      id: id,
      defaultLabel: name,
      category: ShareTemplateCategory.custom,
      canvasWidth: normalized.width,
      canvasHeight: normalized.height,
      backgroundFilePath: backgroundBytesOverride == null && backgroundPath.isNotEmpty ? backgroundPath : null,
      backgroundBytes: backgroundBytesOverride,
      blurStrength: blurStrength,
      bypassBlurCache: bypassBlurCache,
      hasPolaroidBorder: hasPolaroidBorder,
      ink: pStyle.ink,
      polaroidStyle: borderStyle == CustomShareBorderStyle.none ? null : pStyle,
      slotFramePainter: borderStyle == CustomShareBorderStyle.thin ? _paintCustomThinBorder : null,
      foregroundPainter: hasPolaroidBorder
          ? null
          : (canvas, cw, ch, count, spec, watermark) {
              if (watermark.isNotEmpty) {
                _paintCustomBottomWatermark(canvas, cw, ch, watermark);
              }
            },
      layouts: buildCustomShareLayouts(
        cw: normalized.width,
        ch: normalized.height,
        arrangement: effectiveArrangement,
        borderStyle: borderStyle,
        polaroidStyle: pStyle,
      ),
    );
  }

  ShareStyle toShareStyle() => ShareStyle(id, name, ShareTemplateCategory.custom);
}

Size _normalizeCustomCanvasSize(double rawW, double rawH) {
  final w = rawW > 0 ? rawW : 3456.0;
  final h = rawH > 0 ? rawH : 2304.0;
  const maxEdge = 3456.0;
  final scale = maxEdge / math.max(w, h);
  return Size((w * scale).roundToDouble(), (h * scale).roundToDouble());
}

/// Decodes image dimensions from raw encoded [bytes] and returns a normalized
/// canvas size (longest edge 3456px) preserving exact aspect ratio.
Future<Size> customCanvasSizeFromImageBytes(Uint8List bytes) async {
  final decoded = await _decode(bytes);
  if (decoded == null) return const Size(3456.0, 2304.0);
  final size = _normalizeCustomCanvasSize(decoded.width.toDouble(), decoded.height.toDouble());
  decoded.dispose();
  return size;
}

/// Returns the deterministic sibling cache file path for a given resolution
/// [tier] (`'thumb'`, `'preview'`, `'full'`) and [blurred] variant derived from
/// the template's primary [fullBgPath] (`<dir>/<id>_bg.jpg`).
String customBackgroundTierPath(
  String fullBgPath, {
  required String tier,
  required bool blurred,
}) {
  if (tier == 'full' && !blurred) return fullBgPath;
  final dir = p.dirname(fullBgPath);
  final base = p.basenameWithoutExtension(fullBgPath);
  final suffix = blurred ? '_blur_$tier' : '_$tier';
  return p.join(dir, '$base$suffix.jpg');
}

/// Returns all 6 resolution-tier background file paths (3 sharp + 3 blurred)
/// associated with [fullBgPath].
List<String> allCustomBackgroundTierPaths(String fullBgPath) => [
      for (final blurred in [false, true])
        for (final tier in ['thumb', 'preview', 'full'])
          customBackgroundTierPath(fullBgPath, tier: tier, blurred: blurred),
    ];

final Map<String, ui.Image> _customBgMemoryCache = {};

/// Evicts any cached in-memory `ui.Image` entries for [fullBgPath] and all its
/// resolution-tier siblings.
void evictCustomBackgroundMemoryCache(String fullBgPath) {
  for (final path in allCustomBackgroundTierPaths(fullBgPath)) {
    final removed = _customBgMemoryCache.remove(path);
    removed?.dispose();
  }
}

Future<Uint8List> _encodeUiImageJpg(ui.Image image, {int quality = 88}) async {
  final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  if (raw == null) return Uint8List(0);
  final tight = Uint8List(image.width * image.height * 4);
  tight.setRange(0, tight.length, raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes));
  return Uint8List.fromList(
    img.encodeJpg(
      img.Image.fromBytes(
        width: image.width,
        height: image.height,
        bytes: tight.buffer,
        numChannels: 4,
        order: img.ChannelOrder.rgba,
      ),
      quality: quality,
    ),
  );
}

void _paintCustomBottomWatermark(Canvas canvas, double cw, double ch, String watermark) {
  final size = (math.min(cw, ch) * 0.020).clamp(24.0, 48.0);
  final painter = TextPainter(
    text: TextSpan(
      text: watermark,
      style: TextStyle(
        color: const Color(0xF2F3EFE4),
        fontSize: size,
        fontWeight: FontWeight.w600,
        letterSpacing: size * 0.06,
      ),
    ),
    textDirection: TextDirection.ltr,
  );
  painter.layout();
  final padH = size * 0.65;
  final padV = size * 0.24;
  final pillW = painter.width + padH * 2;
  final pillH = painter.height + padV * 2;
  final cy = ch - pillH / 2 - ch * 0.012;
  final pillRect = Rect.fromCenter(center: Offset(cw / 2, cy), width: pillW, height: pillH);
  final pillRRect = RRect.fromRectAndRadius(pillRect, Radius.circular(pillH / 2));
  canvas.drawRRect(
    pillRRect,
    Paint()..color = const Color(0xB81A1612),
  );
  canvas.drawRRect(
    pillRRect,
    Paint()
      ..color = const Color(0x7AF3EFE4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size * 0.055).clamp(1.5, 3.0),
  );
  painter.paint(canvas, Offset(pillRect.center.dx - painter.width / 2, pillRect.center.dy - painter.height / 2));
}

/// Computes the Gaussian blur sigma for a given rendered edge size and
/// continuous [blurStrength] in `[0.0, 1.0]`.
double customBlurSigmaFor(double maxEdge, double blurStrength) =>
    maxEdge * 0.026 * blurStrength.clamp(0.0, 1.0);

Future<ui.Image> _renderCustomBgVariant(
  ui.Image src, {
  required int targetMaxDim,
  required double blurStrength,
}) async {
  final sw = src.width.toDouble();
  final sh = src.height.toDouble();
  final scale = math.max(sw, sh) > targetMaxDim ? targetMaxDim / math.max(sw, sh) : 1.0;
  final tw = math.max(1, (sw * scale).round());
  final th = math.max(1, (sh * scale).round());
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final srcRect = Rect.fromLTWH(0, 0, sw, sh);
  final dstRect = Rect.fromLTWH(0, 0, tw.toDouble(), th.toDouble());
  final paint = Paint()..filterQuality = FilterQuality.medium;
  if (blurStrength > 0.001) {
    final sigma = customBlurSigmaFor(math.max(tw, th).toDouble(), blurStrength);
    paint.imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp);
    canvas.save();
    canvas.clipRect(dstRect);
    canvas.drawImageRect(src, srcRect, dstRect, paint);
    canvas.restore();
  } else {
    canvas.drawImageRect(src, srcRect, dstRect, paint);
  }
  final picture = recorder.endRecording();
  final out = await picture.toImage(tw, th);
  picture.dispose();
  return out;
}

/// Pre-generates and caches all 3 sharp resolution tiers (`thumb`, `preview`,
/// `full`) and, when [blurStrength] > 0, all 3 blurred resolution tiers next
/// to [fullBgPath].
Future<void> precacheCustomBackgroundTiers(
  String fullBgPath,
  Uint8List sourceBytes, {
  double blurStrength = 0.0,
}) async {
  evictCustomBackgroundMemoryCache(fullBgPath);
  final src = await _decode(sourceBytes);
  if (src == null) return;
  try {
    const tiers = [
      ('thumb', shareThumbnailMaxDimension),
      ('preview', sharePreviewMaxDimension),
      ('full', shareExportMaxDimension),
    ];
    for (final (tier, maxDim) in tiers) {
      final sharpImg = await _renderCustomBgVariant(src, targetMaxDim: maxDim, blurStrength: 0.0);
      final sharpPath = customBackgroundTierPath(fullBgPath, tier: tier, blurred: false);
      final sharpBytes = await _encodeUiImageJpg(sharpImg);
      if (sharpBytes.isNotEmpty) {
        await File(sharpPath).writeAsBytes(sharpBytes, flush: true);
      }
      _customBgMemoryCache[sharpPath] = sharpImg;

      if (blurStrength > 0.001) {
        final blurImg = await _renderCustomBgVariant(
          sharpImg,
          targetMaxDim: maxDim,
          blurStrength: blurStrength,
        );
        final blurPath = customBackgroundTierPath(fullBgPath, tier: tier, blurred: true);
        final blurBytes = await _encodeUiImageJpg(blurImg);
        if (blurBytes.isNotEmpty) {
          await File(blurPath).writeAsBytes(blurBytes, flush: true);
        }
        _customBgMemoryCache[blurPath] = blurImg;
      }
    }
  } finally {
    src.dispose();
  }
}

/// Re-generates ONLY the 3 blurred background tiers (`thumb`, `preview`,
/// `full`) from the existing sharp tier caches for [fullBgPath] at the new
/// [blurStrength] (or deletes them if [blurStrength] <= 0.001).
Future<void> recacheCustomBlurredTiers(
  String fullBgPath, {
  required double blurStrength,
}) async {
  const tiers = [
    ('thumb', shareThumbnailMaxDimension),
    ('preview', sharePreviewMaxDimension),
    ('full', shareExportMaxDimension),
  ];
  for (final (tier, maxDim) in tiers) {
    final blurPath = customBackgroundTierPath(fullBgPath, tier: tier, blurred: true);
    _customBgMemoryCache.remove(blurPath)?.dispose();
    if (blurStrength <= 0.001) {
      try {
        final f = File(blurPath);
        if (await f.exists()) await f.delete();
      } catch (_) {}
      continue;
    }
    final sharpPath = customBackgroundTierPath(fullBgPath, tier: tier, blurred: false);
    ui.Image? sharpImg = _customBgMemoryCache[sharpPath];
    var disposeSharp = false;
    if (sharpImg == null) {
      final sharpFile = File(sharpPath);
      final sourceFile = await sharpFile.exists() ? sharpFile : File(fullBgPath);
      if (await sourceFile.exists()) {
        sharpImg = await _decode(await sourceFile.readAsBytes());
        if (sharpImg != null && sourceFile.path == sharpPath) {
          _customBgMemoryCache[sharpPath] = sharpImg;
        } else {
          disposeSharp = sharpImg != null;
        }
      }
    }
    if (sharpImg == null) continue;
    try {
      final blurImg = await _renderCustomBgVariant(
        sharpImg,
        targetMaxDim: maxDim,
        blurStrength: blurStrength,
      );
      final blurBytes = await _encodeUiImageJpg(blurImg);
      if (blurBytes.isNotEmpty) {
        await File(blurPath).writeAsBytes(blurBytes, flush: true);
      }
      _customBgMemoryCache[blurPath] = blurImg;
    } finally {
      if (disposeSharp) sharpImg.dispose();
    }
  }
}

/// Persists [CustomShareTemplate] definitions as JSON alongside their 3-tier
/// sharp and Gaussian-blurred background caches.
class CustomShareTemplateStore {
  final Future<Directory> Function()? _dirProvider;

  const CustomShareTemplateStore({Future<Directory> Function()? directoryProvider})
      : _dirProvider = directoryProvider;

  Future<Directory> _baseDir() async {
    final root = _dirProvider != null ? await _dirProvider() : await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(root.path, 'custom_share_templates'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<File> _indexFile() async => File(p.join((await _baseDir()).path, 'templates.json'));

  Future<List<CustomShareTemplate>> loadAll() async {
    try {
      final file = await _indexFile();
      if (!await file.exists()) return [];
      final raw = jsonDecode(await file.readAsString());
      if (raw is! List) return [];
      final templates = <CustomShareTemplate>[];
      for (final entry in raw) {
        if (entry is Map) {
          final template = CustomShareTemplate.fromJson(entry.cast<String, Object?>());
          registerCustomShareTemplateSpec(template.toSpec());
          templates.add(template);
        }
      }
      return templates;
    } catch (_) {
      return [];
    }
  }

  Future<List<CustomShareTemplate>> save(
    CustomShareTemplate template, {
    Uint8List? backgroundBytes,
    bool recacheBlur = false,
  }) async {
    final dir = await _baseDir();
    var saved = template;
    if (backgroundBytes != null && backgroundBytes.isNotEmpty) {
      final bgFile = File(p.join(dir.path, '${template.id}_bg.jpg'));
      await precacheCustomBackgroundTiers(
        bgFile.path,
        backgroundBytes,
        blurStrength: template.blurStrength,
      );
      saved = template.copyWith(backgroundPath: bgFile.path);
    } else if (recacheBlur && template.backgroundPath.isNotEmpty) {
      await recacheCustomBlurredTiers(
        template.backgroundPath,
        blurStrength: template.blurStrength,
      );
    }
    final all = await loadAll();
    final idx = all.indexWhere((t) => t.id == saved.id);
    if (idx >= 0) {
      all[idx] = saved;
    } else {
      all.add(saved);
    }
    await _writeIndex(all);
    registerCustomShareTemplateSpec(saved.toSpec());
    return all;
  }

  Future<List<CustomShareTemplate>> delete(String templateId) async {
    final all = await loadAll();
    CustomShareTemplate? removed;
    all.removeWhere((t) {
      if (t.id == templateId) {
        removed = t;
        return true;
      }
      return false;
    });
    await _writeIndex(all);
    unregisterCustomShareTemplateSpec(templateId);
    if (removed != null && removed!.backgroundPath.isNotEmpty) {
      evictCustomBackgroundMemoryCache(removed!.backgroundPath);
      for (final tierPath in allCustomBackgroundTierPaths(removed!.backgroundPath)) {
        try {
          final file = File(tierPath);
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }
    }
    return all;
  }

  Future<void> _writeIndex(List<CustomShareTemplate> templates) async {
    final file = await _indexFile();
    final payload = [for (final t in templates) t.toJson()];
    await file.writeAsString(jsonEncode(payload), flush: true);
  }
}
