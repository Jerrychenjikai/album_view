part of 'share_card.dart';

/// Declarative registry of all 9 share card templates.
///
/// Every template is defined purely as a [ShareTemplateSpec] containing:
/// 1. Background image asset path (`backgroundAsset`) or programmatic painter
///    (`backgroundPainter`)
/// 2. Exact 4-corner normalized quads for 1, 2, and 3 photos (`layouts`)
/// 3. Whether photos use Polaroid borders (`hasPolaroidBorder`), which also
///    selects the holiday sticker placement strategy
/// 4. Optional styling/decoration parameters (`saturate`, `warm`, `grain`,
///    `grayscale`, `polaroidStyle`, `slotFramePainter`, `foregroundPainter`).
final List<ShareTemplateSpec> shareTemplateSpecs = [
  _buildDeskSpec(),
  _buildBoardSpec(),
  _buildGallerySpec(),
  _buildAlbumSpec(),
  _buildFramesSpec(),
  _buildFilmSpec(),
  _buildPolaroidSpec(),
  _buildNewspaperSpec(),
  _buildCollageSpec(),
];

final Map<String, ShareTemplateSpec> _templateSpecsById = {
  for (final spec in shareTemplateSpecs) spec.id: spec,
};

ShareTemplateSpec _buildDeskSpec() {
  const cw = 3456.0;
  const ch = 2304.0;
  const polaroid = SharePolaroidStyle(
    frame: Color(0xFFB59262),
    ink: Color(0xFF4A3424),
  );
  return ShareTemplateSpec(
    id: 'desk',
    defaultLabel: '木桌',
    category: ShareTemplateCategory.polaroid,
    canvasWidth: cw,
    canvasHeight: ch,
    backgroundAsset: 'assets/share_desk.jpg',
    hasPolaroidBorder: true,
    saturate: 0.72,
    ink: polaroid.ink,
    polaroidStyle: polaroid,
    layouts: _buildPrintLayouts(
      cw: cw,
      ch: ch,
      style: polaroid,
      rawLayouts: const [
        [(x: 0.50, y: 0.46, w: 0.34, rot: -0.035, mark: true)],
        [
          (x: 0.36, y: 0.48, w: 0.30, rot: -0.09, mark: false),
          (x: 0.66, y: 0.45, w: 0.30, rot: 0.08, mark: true),
        ],
        [
          (x: 0.30, y: 0.50, w: 0.27, rot: -0.11, mark: false),
          (x: 0.51, y: 0.43, w: 0.30, rot: 0.018, mark: true),
          (x: 0.72, y: 0.49, w: 0.27, rot: 0.10, mark: false),
        ],
      ],
    ),
  );
}

ShareTemplateSpec _buildBoardSpec() {
  const cw = 3456.0;
  const ch = 2304.0;
  const polaroid = SharePolaroidStyle(
    frame: Color(0xFFF6E7C4),
    ink: Color(0xFF5C4030),
    pins: true,
  );
  return ShareTemplateSpec(
    id: 'board',
    defaultLabel: '公告板',
    category: ShareTemplateCategory.polaroid,
    canvasWidth: cw,
    canvasHeight: ch,
    backgroundAsset: 'assets/share_board.jpg',
    hasPolaroidBorder: true,
    saturate: 1.22,
    ink: polaroid.ink,
    polaroidStyle: polaroid,
    layouts: _buildPrintLayouts(
      cw: cw,
      ch: ch,
      style: polaroid,
      rawLayouts: const [
        [(x: 0.50, y: 0.50, w: 0.32, rot: -0.03, mark: true)],
        [
          (x: 0.34, y: 0.46, w: 0.28, rot: -0.06, mark: false),
          (x: 0.66, y: 0.56, w: 0.28, rot: 0.07, mark: true),
        ],
        [
          (x: 0.30, y: 0.40, w: 0.26, rot: -0.08, mark: false),
          (x: 0.52, y: 0.60, w: 0.28, rot: 0.02, mark: true),
          (x: 0.72, y: 0.42, w: 0.26, rot: 0.09, mark: false),
        ],
      ],
    ),
  );
}

ShareTemplateSpec _buildGallerySpec() {
  const cw = 3456.0;
  const ch = 2304.0;
  const spots = [
    (x: 0.17, y: 0.37, w: 0.30),
    (x: 0.50, y: 0.35, w: 0.33),
    (x: 0.83, y: 0.37, w: 0.30),
  ];

  List<ShareTemplateSlot> buildCount(int count) {
    final place = _occupiedSpots(count);
    return [
      for (var i = 0; i < place.length; i++)
        () {
          final spot = spots[place[i]];
          final mark = count >= 2 ? i == 1 : true;
          final pw = spot.w * cw;
          final ph = pw * 1.12;
          final edge = pw * 0.028;
          final mat = pw * 0.05;
          final bottom = mark ? pw * 0.11 : mat;
          final winW = pw - (edge + mat) * 2;
          final winH = ph - edge - mat - bottom;
          final localCy = (edge + mat - bottom) / 2;
          return ShareTemplateSlot(
            photoIndex: i,
            showWatermark: mark,
            quad: _rotatedRectQuad(
              cx: spot.x * cw,
              cy: spot.y * ch + localCy,
              w: winW,
              h: winH,
              rot: 0,
              cw: cw,
              ch: ch,
            ),
            galleryFrame: ShareGalleryPlacement(
              centerX: spot.x,
              centerY: spot.y,
              widthFrac: spot.w,
            ),
          );
        }(),
    ];
  }

  return ShareTemplateSpec(
    id: 'gallery',
    defaultLabel: '画廊',
    category: ShareTemplateCategory.gallery,
    canvasWidth: cw,
    canvasHeight: ch,
    backgroundAsset: 'assets/share_gallery.jpg',
    backgroundPainter: (canvas, cw, ch, photos, spec, watermark, grain) async {
      for (final spot in spots) {
        final center = Offset(spot.x * cw, spot.y * ch);
        final rx = cw * 0.22;
        final ry = ch * 0.4;
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.scale(1, ry / rx);
        canvas.drawCircle(
          Offset.zero,
          rx,
          Paint()
            ..shader = ui.Gradient.radial(
              Offset.zero,
              rx,
              const [Color(0x80FFF8E6), Color(0x38FFE2B0), Color(0x14D2A86E), Color(0x00B48C50)],
              const [0, 0.32, 0.68, 1],
            ),
        );
        canvas.restore();
      }
    },
    slotFramePainter: _paintGallerySlotFrame,
    hasPolaroidBorder: false,
    saturate: 1.06,
    ink: const Color(0xFF5C5148),
    layouts: [buildCount(1), buildCount(2), buildCount(3)],
  );
}

void _paintGallerySlotFrame(
  Canvas canvas,
  double cw,
  double ch,
  ShareTemplateSlot slot,
  ShareTemplateSpec spec,
  String watermark,
) {
  final frame = slot.galleryFrame;
  if (frame == null) return;
  final pw = frame.widthFrac * cw;
  final ph = pw * 1.12;
  final edge = pw * 0.028;
  final mat = pw * 0.05;
  final bottom = slot.showWatermark ? pw * 0.11 : mat;
  canvas.save();
  canvas.translate(frame.centerX * cw, frame.centerY * ch);
  final outer = Rect.fromCenter(center: Offset.zero, width: pw, height: ph);
  canvas.drawRect(
    outer.shift(const Offset(0, 16)),
    Paint()
      ..color = const Color(0x48202818)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
  );
  canvas.drawRect(outer, Paint()..color = const Color(0xFF2E2924));
  canvas.drawRect(outer.deflate(edge), Paint()..color = const Color(0xFFF4EFE6));
  if (slot.showWatermark) {
    final winBottom = outer.top + edge + mat + (outer.height - edge - mat - bottom);
    _watermark(canvas, winBottom + (outer.bottom - edge - winBottom) / 2, pw * 0.86, spec.ink, watermark);
  }
  canvas.restore();
}

ShareTemplateSpec _buildAlbumSpec() {
  const cw = 3456.0;
  const ch = 2304.0;
  const polaroid = SharePolaroidStyle(
    frame: Color(0xFFD9CDB4),
    frameEnd: Color(0xFFB7A88C),
    ink: Color(0xFF6A5E50),
    pad: 0.04,
    foot: 0.145,
  );
  return ShareTemplateSpec(
    id: 'album',
    defaultLabel: '相簿',
    category: ShareTemplateCategory.polaroid,
    canvasWidth: cw,
    canvasHeight: ch,
    backgroundAsset: 'assets/share_album.jpg',
    hasPolaroidBorder: true,
    saturate: 0.74,
    grain: 0.28,
    ink: polaroid.ink,
    polaroidStyle: polaroid,
    layouts: _buildPrintLayouts(
      cw: cw,
      ch: ch,
      style: polaroid,
      rawLayouts: const [
        [(x: 0.71, y: 0.50, w: 0.31, rot: 0.045, mark: true)],
        [
          (x: 0.29, y: 0.50, w: 0.27, rot: -0.05, mark: false),
          (x: 0.71, y: 0.48, w: 0.27, rot: 0.05, mark: true),
        ],
        [
          (x: 0.29, y: 0.48, w: 0.27, rot: -0.04, mark: false),
          (x: 0.70, y: 0.30, w: 0.21, rot: 0.06, mark: false),
          (x: 0.72, y: 0.65, w: 0.21, rot: -0.035, mark: true),
        ],
      ],
    ),
  );
}

ShareTemplateSpec _buildFramesSpec() {
  const cw = 3456.0;
  const ch = 2304.0;
  const rawQuads = [
    [Offset(0.1840, 0.2778), Offset(0.3443, 0.2873), Offset(0.3119, 0.7005), Offset(0.1493, 0.6684)],
    [Offset(0.4369, 0.2873), Offset(0.6014, 0.2958), Offset(0.5712, 0.7099), Offset(0.4057, 0.6814)],
    [Offset(0.6979, 0.2943), Offset(0.8640, 0.3021), Offset(0.8293, 0.7326), Offset(0.6672, 0.7023)],
  ];
  final outsetQuads = [for (final q in rawQuads) _outsetQuad(q, 1.03)];

  List<ShareTemplateSlot> buildCount(int count) {
    final place = _occupiedSpots(count);
    return [
      for (var i = 0; i < place.length; i++)
        ShareTemplateSlot(photoIndex: i, quad: outsetQuads[place[i]]),
    ];
  }

  return ShareTemplateSpec(
    id: 'frames',
    defaultLabel: '相框',
    category: ShareTemplateCategory.gallery,
    canvasWidth: cw,
    canvasHeight: ch,
    backgroundAsset: 'assets/share_frames.jpg',
    hasPolaroidBorder: false,
    saturate: 1.04,
    warm: 0.5,
    ink: const Color(0xFFF3DCB0),
    foregroundPainter: (canvas, cw, ch, count, spec, watermark) {
      if (count > 0) _frameCaption(canvas, cw, ch, watermark);
    },
    layouts: [buildCount(1), buildCount(2), buildCount(3)],
  );
}

ShareTemplateSpec _buildFilmSpec() {
  const cw = _filmW;
  const ch = _filmH;
  final stripW = cw * 0.4;
  final stripX = (cw - stripW) / 2;
  final rebate = stripW * 0.15;
  final frameW = stripW - rebate * 2;
  final frameH = frameW * 1.5;
  final gap = frameH * 0.095;
  final pitch = frameH + gap;
  final total = frameH * 3 + gap * 2;
  final top = (ch - total) / 2;
  const angle = 0.055;
  final pivot = Offset(stripX + stripW / 2, ch / 2);
  final cosA = math.cos(angle);
  final sinA = math.sin(angle);

  List<ShareTemplateSlot> buildCount(int count) {
    final place = _occupiedSpots(count);
    return [
      for (var i = 0; i < place.length; i++)
        () {
          final rect = Rect.fromLTWH(stripX + rebate, top + place[i] * pitch, frameW, frameH);
          final dx = rect.center.dx - pivot.dx;
          final dy = rect.center.dy - pivot.dy;
          final worldCx = pivot.dx + dx * cosA - dy * sinA;
          final worldCy = pivot.dy + dx * sinA + dy * cosA;
          return ShareTemplateSlot(
            photoIndex: i,
            quad: _rotatedRectQuad(
              cx: worldCx,
              cy: worldCy,
              w: frameW,
              h: frameH,
              rot: angle,
              cw: cw,
              ch: ch,
            ),
          );
        }(),
    ];
  }

  return ShareTemplateSpec(
    id: 'film',
    defaultLabel: '胶片',
    category: ShareTemplateCategory.editorial,
    canvasWidth: cw,
    canvasHeight: ch,
    backgroundAsset: null,
    backgroundPainter: (canvas, cw, ch, photos, spec, watermark, grain) async {
      final sw = cw * 0.4;
      canvas.drawRect(Rect.fromLTWH(0, 0, cw, ch), Paint()..color = _filmPaper);
      _filmStrip(canvas, cw, ch, -sw * 0.62, sw, photos, spec, grain!, true, 0.46, -0.11, watermark);
      _filmStrip(canvas, cw, ch, cw - sw * 0.38, sw, photos, spec, grain, true, -0.22, 0.13, watermark);
      _paintFilmCenterBase(canvas, cw, ch, sw);
    },
    foregroundPainter: (canvas, cw, ch, count, spec, watermark) {
      _paintFilmCenterOverlay(canvas, cw, ch, cw * 0.4, count, watermark);
    },
    hasPolaroidBorder: false,
    saturate: 0.74,
    grain: 0.28,
    photoMultiplyTint: const Color(0x38E6D3B0),
    ink: const Color(0xFFE6D3B0),
    layouts: [buildCount(1), buildCount(2), buildCount(3)],
  );
}

ShareTemplateSpec _buildPolaroidSpec() {
  const cw = 2304.0;
  const ch = 3456.0;
  const polaroid = SharePolaroidStyle(
    frame: Color(0xFFF7F5F0),
    ink: Color(0xFF6E675F),
    pad: 0.058,
    foot: 0.19,
  );
  final lipM = -0.3602 * (ch / 1728) / (cw / 1152);
  final lipB = 435.8 * (ch / 1728);
  final rot0 = math.atan(lipM);
  final pw0 = cw * 0.38;
  final ph0 = pw0 * 1.22;
  final anchorX = cw * 0.25;
  final anchorY = lipM * anchorX + lipB;
  final tuck = ph0 * 0.042;
  final cx0 = (anchorX - (ph0 / 2 + tuck) * math.sin(rot0)) / cw;
  final cy0 = (anchorY + (ph0 / 2) * math.cos(rot0) - tuck * math.cos(rot0)) / ch;

  final lipSlot = _makePolaroidSlot(
    photoIndex: 0,
    cardCenterX: cx0,
    cardCenterY: cy0,
    widthFrac: 0.38,
    rotation: rot0,
    cw: cw,
    ch: ch,
    polaroidStyle: polaroid,
    showWatermark: true,
    avoidTopSticker: true,
  );

  return ShareTemplateSpec(
    id: 'polaroid',
    defaultLabel: '拍立得',
    category: ShareTemplateCategory.polaroid,
    canvasWidth: cw,
    canvasHeight: ch,
    backgroundAsset: 'assets/share_polaroid.jpg',
    hasPolaroidBorder: true,
    saturate: 1.0,
    ink: polaroid.ink,
    polaroidStyle: polaroid,
    layouts: [
      [lipSlot],
      [
        _makePolaroidSlot(
          photoIndex: 1,
          cardCenterX: 0.74,
          cardCenterY: 0.66,
          widthFrac: 0.44,
          rotation: 0.08,
          cw: cw,
          ch: ch,
          polaroidStyle: polaroid,
        ),
        lipSlot,
      ],
      [
        _makePolaroidSlot(
          photoIndex: 2,
          cardCenterX: 0.32,
          cardCenterY: 0.74,
          widthFrac: 0.46,
          rotation: -0.07,
          cw: cw,
          ch: ch,
          polaroidStyle: polaroid,
        ),
        _makePolaroidSlot(
          photoIndex: 1,
          cardCenterX: 0.76,
          cardCenterY: 0.50,
          widthFrac: 0.40,
          rotation: 0.11,
          cw: cw,
          ch: ch,
          polaroidStyle: polaroid,
        ),
        lipSlot,
      ],
    ],
  );
}

ShareTemplateSpec _buildNewspaperSpec() {
  const cw = 2592.0;
  const ch = 3456.0;
  const inset = cw * 0.004;
  const gap = cw * 0.006;
  final area = Rect.fromLTRB(
    cw * 0.2442 + inset,
    ch * 0.2839 + inset,
    cw * 0.7558 - inset,
    ch * 0.5833 - inset,
  );
  return ShareTemplateSpec(
    id: 'newspaper',
    defaultLabel: '报纸',
    category: ShareTemplateCategory.editorial,
    canvasWidth: cw,
    canvasHeight: ch,
    backgroundAsset: 'assets/share_newspaper.jpg',
    hasPolaroidBorder: false,
    saturate: 0.0,
    grayscale: true,
    ink: const Color(0xFF1E1C1A),
    layouts: _buildCollageLayouts(cw: cw, ch: ch, area: area, gap: gap),
  );
}

ShareTemplateSpec _buildCollageSpec() {
  const cw = 3456.0;
  const ch = 2304.0;
  const margin = cw * 0.032;
  const bottomMargin = ch * 0.068;
  const gap = cw * 0.014;
  final area = Rect.fromLTRB(margin, margin, cw - margin, ch - bottomMargin);
  return ShareTemplateSpec(
    id: 'collage',
    defaultLabel: '拼图',
    category: ShareTemplateCategory.editorial,
    canvasWidth: cw,
    canvasHeight: ch,
    backgroundAsset: null,
    backgroundPainter: (canvas, cw, ch, photos, spec, watermark, grain) async {
      canvas.drawRect(Rect.fromLTWH(0, 0, cw, ch), Paint()..color = const Color(0xFFFFFFFF));
    },
    foregroundPainter: (canvas, cw, ch, count, spec, watermark) {
      if (count > 0 && watermark.isNotEmpty) {
        final size = (bottomMargin * 0.30).clamp(24.0, 52.0);
        final painter = TextPainter(
          text: TextSpan(
            text: watermark,
            style: TextStyle(
              color: spec.ink,
              fontSize: size,
              fontWeight: FontWeight.w500,
              letterSpacing: size * 0.08,
            ),
          ),
          textDirection: TextDirection.ltr,
        );
        painter.layout();
        painter.paint(canvas, Offset((cw - painter.width) / 2, ch - bottomMargin / 2 - painter.height / 2));
      }
    },
    hasPolaroidBorder: false,
    saturate: 1.0,
    ink: const Color(0xFF7A7670),
    layouts: _buildCollageLayouts(cw: cw, ch: ch, area: area, gap: gap),
  );
}
