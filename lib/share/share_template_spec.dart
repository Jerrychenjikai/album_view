part of 'share_card.dart';

/// Programmatic background painter for templates without a static background
/// image (e.g. `film`, `collage`) or with dynamic background lighting (`gallery`).
typedef ShareBackgroundPainter = Future<void> Function(
  Canvas canvas,
  double cw,
  double ch,
  List<ui.Image> photos,
  ShareTemplateSpec spec,
  String watermark,
  ui.Image? grain,
);

/// Optional foreground overlay painter drawn after all photo slots (e.g. film
/// frame numbers, frames caption, collage watermark).
typedef ShareForegroundPainter = void Function(
  Canvas canvas,
  double cw,
  double ch,
  int photoCount,
  ShareTemplateSpec spec,
  String watermark,
);

/// Optional per-slot frame painter drawn directly behind a non-Polaroid photo
/// window (e.g. Gallery Wall drop shadow, wooden frame, mat, and watermark).
typedef ShareSlotFramePainter = void Function(
  Canvas canvas,
  double cw,
  double ch,
  ShareTemplateSlot slot,
  ShareTemplateSpec spec,
  String watermark,
);

/// Polaroid border styling shared by templates with `hasPolaroidBorder == true`.
class SharePolaroidStyle {
  final Color frame;
  final Color? frameEnd;
  final Color ink;
  final bool pins;
  final double pad;
  final double foot;

  const SharePolaroidStyle({
    required this.frame,
    required this.ink,
    this.frameEnd,
    this.pins = false,
    this.pad = 0.065,
    this.foot = 0.2,
  });
}

/// Polaroid card transform metadata attached to a slot when
/// `ShareTemplateSpec.hasPolaroidBorder == true`.
class SharePolaroidPlacement {
  final double centerX;
  final double centerY;
  final double widthFrac;
  final double rotation;
  final bool avoidTopSticker;

  const SharePolaroidPlacement({
    required this.centerX,
    required this.centerY,
    required this.widthFrac,
    required this.rotation,
    this.avoidTopSticker = false,
  });
}

/// Gallery frame metadata attached to a slot in the `gallery` template.
class ShareGalleryPlacement {
  final double centerX;
  final double centerY;
  final double widthFrac;

  const ShareGalleryPlacement({
    required this.centerX,
    required this.centerY,
    required this.widthFrac,
  });
}

/// One photo slot inside a [ShareTemplateSpec] layout (already ordered
/// back-to-front by `zOrder`).
///
/// Every slot defines its exact 4 normalized corner coordinates
/// `[topLeft, topRight, bottomRight, bottomLeft]` (`0..1` of canvas),
/// stretched uniformly via the quad-warp algorithm in Dart, Flutter preview,
/// iOS, and Android.
class ShareTemplateSlot {
  final int photoIndex;
  final List<Offset> quad;
  final bool showWatermark;
  final double cornerRadius;
  final SharePolaroidPlacement? polaroid;
  final ShareGalleryPlacement? galleryFrame;

  const ShareTemplateSlot({
    required this.photoIndex,
    required this.quad,
    this.showWatermark = false,
    this.cornerRadius = 0,
    this.polaroid,
    this.galleryFrame,
  });
}

/// Declarative, data-driven specification of a share card template.
///
/// Both static image rendering (`composeShareCard*`) and Live Photo layered
/// composition (`composeShareCardLayers`, `sharePhotoSlots`) are driven purely
/// by this data structure + user settings.
class ShareTemplateSpec {
  final String id;
  final String defaultLabel;
  final ShareTemplateCategory category;
  final double canvasWidth;
  final double canvasHeight;

  /// Background image asset path, or `null` when drawn programmatically by
  /// [backgroundPainter] or provided via [backgroundFilePath] / [backgroundBytes].
  final String? backgroundAsset;

  /// Optional local file path for a user-supplied custom template background.
  final String? backgroundFilePath;

  /// Optional in-memory background bytes (used while editing an unsaved custom
  /// template).
  final Uint8List? backgroundBytes;

  /// Continuous Gaussian blur strength for the background image in `[0.0, 1.0]`.
  /// `0.0` disables blur; larger values increase blur radius proportionally to
  /// the rendered tier's resolution.
  final double blurStrength;

  /// When `true`, bypasses pre-cached blurred background tiers so interactive
  /// slider scrubbing always renders the exact live [blurStrength].
  final bool bypassBlurCache;

  /// Optional programmatic background painter (for templates without an image
  /// asset, or extra lighting painted on top of [backgroundAsset]).
  final ShareBackgroundPainter? backgroundPainter;

  /// Photo slot layouts for 1, 2, and 3 photos (`layouts[count - 1]`), ordered
  /// back-to-front (`zOrder`). Every slot carries its 4-corner normalized quad.
  final List<List<ShareTemplateSlot>> layouts;

  /// Whether this template renders Polaroid borders around photos.
  /// Also selects the holiday sticker placement strategy:
  /// - `true`: per-photo Polaroid border sticker (`_drawHolidaySticker`)
  /// - `false`: pick 1 eligible photo and 2 random corners (`_paintNonPolaroidCornerStickers`)
  final bool hasPolaroidBorder;

  /// Color & texture adjustments applied uniformly to every photo slot.
  final double saturate;
  final double warm;
  final double grain;
  final bool grayscale;
  final Color? photoMultiplyTint;
  final Color ink;

  /// Optional Polaroid styling (required when [hasPolaroidBorder] is `true`).
  final SharePolaroidStyle? polaroidStyle;

  /// Optional per-slot frame painter for non-Polaroid framed templates (`gallery`).
  final ShareSlotFramePainter? slotFramePainter;

  /// Optional foreground painter rendered after all photos (`film`, `frames`, `collage`).
  final ShareForegroundPainter? foregroundPainter;

  const ShareTemplateSpec({
    required this.id,
    required this.defaultLabel,
    required this.category,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.layouts,
    required this.hasPolaroidBorder,
    this.backgroundAsset,
    this.backgroundFilePath,
    this.backgroundBytes,
    this.blurStrength = 0.0,
    this.bypassBlurCache = false,
    this.backgroundPainter,
    this.saturate = 1.0,
    this.warm = 0,
    this.grain = 0,
    this.grayscale = false,
    this.photoMultiplyTint,
    this.ink = const Color(0xFF4A3424),
    this.polaroidStyle,
    this.slotFramePainter,
    this.foregroundPainter,
  });

  double get aspectRatio => canvasWidth / canvasHeight;
  bool get isPortrait => canvasHeight > canvasWidth;
}

/// Builds a normalized 4-corner quad `[tl, tr, br, bl]` for an axis-aligned
/// pixel rectangle on a ([cw], [ch]) canvas.
List<Offset> _rectQuad(Rect rect, double cw, double ch) => [
      Offset(rect.left / cw, rect.top / ch),
      Offset(rect.right / cw, rect.top / ch),
      Offset(rect.right / cw, rect.bottom / ch),
      Offset(rect.left / cw, rect.bottom / ch),
    ];

/// Builds a normalized 4-corner quad `[tl, tr, br, bl]` for a rotated
/// rectangle centered at pixel ([cx], [cy]) with pixel size ([w], [h]).
List<Offset> _rotatedRectQuad({
  required double cx,
  required double cy,
  required double w,
  required double h,
  required double rot,
  required double cw,
  required double ch,
}) {
  final hw = w / 2;
  final hh = h / 2;
  final cosR = math.cos(rot);
  final sinR = math.sin(rot);
  Offset corner(double lx, double ly) => Offset(
        (cx + lx * cosR - ly * sinR) / cw,
        (cy + lx * sinR + ly * cosR) / ch,
      );
  return [
    corner(-hw, -hh),
    corner(hw, -hh),
    corner(hw, hh),
    corner(-hw, hh),
  ];
}

/// Outsets a normalized 4-corner quad outward from its centroid by [factor].
List<Offset> _outsetQuad(List<Offset> raw, double factor) {
  final center = raw.reduce((a, b) => a + b) / raw.length.toDouble();
  return [for (final pt in raw) center + (pt - center) * factor];
}

/// Computes a [ShareTemplateSlot] for one Polaroid card, deriving its exact
/// photo-window 4-corner normalized quad from the Polaroid geometry.
ShareTemplateSlot _makePolaroidSlot({
  required int photoIndex,
  required double cardCenterX,
  required double cardCenterY,
  required double widthFrac,
  required double rotation,
  required double cw,
  required double ch,
  required SharePolaroidStyle polaroidStyle,
  bool showWatermark = false,
  bool avoidTopSticker = false,
}) {
  final pw = widthFrac * cw;
  final ph = pw * 1.22;
  final pad = pw * polaroidStyle.pad;
  final bottom = ph * polaroidStyle.foot;
  final winW = pw - pad * 2;
  final winH = ph - pad - bottom;
  final localCy = (pad - bottom) / 2;
  final cosR = math.cos(rotation);
  final sinR = math.sin(rotation);
  final worldCx = cardCenterX * cw - localCy * sinR;
  final worldCy = cardCenterY * ch + localCy * cosR;
  return ShareTemplateSlot(
    photoIndex: photoIndex,
    quad: _rotatedRectQuad(
      cx: worldCx,
      cy: worldCy,
      w: winW,
      h: winH,
      rot: rotation,
      cw: cw,
      ch: ch,
    ),
    showWatermark: showWatermark,
    cornerRadius: 4.0 / cw,
    polaroid: SharePolaroidPlacement(
      centerX: cardCenterX,
      centerY: cardCenterY,
      widthFrac: widthFrac,
      rotation: rotation,
      avoidTopSticker: avoidTopSticker,
    ),
  );
}

/// Builds 1/2/3-photo Polaroid layouts ordered back-to-front (`[0, 2, 1]` for 3).
List<List<ShareTemplateSlot>> _buildPrintLayouts({
  required double cw,
  required double ch,
  required SharePolaroidStyle style,
  required List<List<({double x, double y, double w, double rot, bool mark})>> rawLayouts,
}) {
  return [
    for (final layout in rawLayouts)
      [
        for (final index in (layout.length == 3 ? const [0, 2, 1] : List<int>.generate(layout.length, (i) => i)))
          _makePolaroidSlot(
            photoIndex: index,
            cardCenterX: layout[index].x,
            cardCenterY: layout[index].y,
            widthFrac: layout[index].w,
            rotation: layout[index].rot,
            cw: cw,
            ch: ch,
            polaroidStyle: style,
            showWatermark: layout[index].mark,
          ),
      ],
  ];
}

/// Builds 1/2/3-photo straight collage layouts inside a pixel rectangle [area]:
/// - 1 photo: fills [area]
/// - 2 photos: side-by-side (left / right)
/// - 3 photos: 2 stacked on the left, 1 full-height on the right
List<List<ShareTemplateSlot>> _buildCollageLayouts({
  required double cw,
  required double ch,
  required Rect area,
  required double gap,
}) {
  final colW = (area.width - gap) / 2;
  final rowH = (area.height - gap) / 2;
  return [
    [
      ShareTemplateSlot(photoIndex: 0, quad: _rectQuad(area, cw, ch)),
    ],
    [
      ShareTemplateSlot(photoIndex: 0, quad: _rectQuad(Rect.fromLTWH(area.left, area.top, colW, area.height), cw, ch)),
      ShareTemplateSlot(
        photoIndex: 1,
        quad: _rectQuad(Rect.fromLTWH(area.left + colW + gap, area.top, colW, area.height), cw, ch),
      ),
    ],
    [
      ShareTemplateSlot(photoIndex: 0, quad: _rectQuad(Rect.fromLTWH(area.left, area.top, colW, rowH), cw, ch)),
      ShareTemplateSlot(
        photoIndex: 1,
        quad: _rectQuad(Rect.fromLTWH(area.left, area.top + rowH + gap, colW, rowH), cw, ch),
      ),
      ShareTemplateSlot(
        photoIndex: 2,
        quad: _rectQuad(Rect.fromLTWH(area.left + colW + gap, area.top, colW, area.height), cw, ch),
      ),
    ],
  ];
}
