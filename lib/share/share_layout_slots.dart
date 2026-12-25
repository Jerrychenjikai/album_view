part of 'share_card.dart';

/// Normalized geometry of one photo window inside a composed share card.
///
/// All coordinates are expressed as fractions of the card width (`0..1`) and
/// card height (`0..1`), so the same slot layout works identically for:
/// - on-screen live preview video overlays in `ShareSheet`
/// - native iOS / Android Live Photo video composition.
class SharePhotoSlot {
  final int photoIndex;
  final double centerX;
  final double centerY;
  final double width;
  final double height;
  final double rotation;
  final int zOrder;
  final double cornerRadius;
  final bool grayscale;

  /// Optional 4-point normalized quadrilateral (`[tl, tr, br, bl]`, each in
  /// `0..1` card coordinates) used by perspective/sheared styles such as
  /// `frames` (`lib/share/share_frames.dart`).
  final List<Offset>? quad;

  const SharePhotoSlot({
    required this.photoIndex,
    required this.centerX,
    required this.centerY,
    required this.width,
    required this.height,
    required this.rotation,
    required this.zOrder,
    this.cornerRadius = 0,
    this.grayscale = false,
    this.quad,
  });

  Map<String, Object?> toMap() => {
        'photoIndex': photoIndex,
        'centerX': centerX,
        'centerY': centerY,
        'width': width,
        'height': height,
        'rotation': rotation,
        'zOrder': zOrder,
        'cornerRadius': cornerRadius,
        if (grayscale) 'grayscale': true,
        if (quad != null && quad!.length == 4)
          'quad': [
            for (final pt in quad!) {'x': pt.dx, 'y': pt.dy},
          ],
      };
}

/// Computes the normalized photo window slots for [styleId] with [photoCount]
/// photos (`1..3`), matching the exact geometry painted by `composeShareCard`.
List<SharePhotoSlot> sharePhotoSlots({
  required String styleId,
  required int photoCount,
}) {
  final count = photoCount.clamp(0, 3);
  if (count <= 0) return const [];
  final style = _styles[styleId];
  if (style == null) return const [];

  final cw = style.newspaper
      ? 2592.0
      : (style.film || style.polaroid)
          ? 2304.0
          : 3456.0;
  final ch = (style.film || style.polaroid || style.newspaper) ? 3456.0 : 2304.0;

  if (style.film) {
    return _filmPhotoSlots(cw, ch, count);
  }
  if (style.polaroid) {
    return _polaroidDeskPhotoSlots(cw, ch, count, style);
  }
  if (style.gallery) {
    return _galleryPhotoSlots(cw, ch, count);
  }
  if (style.frames) {
    return _framesPhotoSlots(cw, ch, count);
  }
  if (style.newspaper) {
    return _newspaperPhotoSlots(cw, ch, count);
  }
  if (style.collage) {
    return _collagePhotoSlots(cw, ch, count);
  }
  return _printPhotoSlots(cw, ch, count, style);
}

SharePhotoSlot _polaroidWindowSlot({
  required int photoIndex,
  required double cardCenterX,
  required double cardCenterY,
  required double pw,
  required double ph,
  required double rot,
  required double padFrac,
  required double footFrac,
  required double cw,
  required double ch,
  required int zOrder,
}) {
  final pad = pw * padFrac;
  final bottom = ph * footFrac;
  final winW = pw - pad * 2;
  final winH = ph - pad - bottom;
  // Local offset of the photo window center relative to the Polaroid frame center.
  final localCy = (pad - bottom) / 2;
  final cosR = math.cos(rot);
  final sinR = math.sin(rot);
  final worldCx = cardCenterX - localCy * sinR;
  final worldCy = cardCenterY + localCy * cosR;
  return SharePhotoSlot(
    photoIndex: photoIndex,
    centerX: worldCx / cw,
    centerY: worldCy / ch,
    width: winW / cw,
    height: winH / ch,
    rotation: rot,
    zOrder: zOrder,
    cornerRadius: 4.0 / cw,
  );
}

List<SharePhotoSlot> _printPhotoSlots(double cw, double ch, int count, _Style style) {
  final slots = style.layouts[count - 1];
  final order = count == 3 ? const [0, 2, 1] : List<int>.generate(count, (i) => i);
  final result = <SharePhotoSlot>[];
  for (var z = 0; z < order.length; z++) {
    final index = order[z];
    final slot = slots[index];
    final pw = slot.w * cw;
    final ph = pw * 1.22;
    result.add(
      _polaroidWindowSlot(
        photoIndex: index,
        cardCenterX: slot.x * cw,
        cardCenterY: slot.y * ch,
        pw: pw,
        ph: ph,
        rot: slot.rot,
        padFrac: style.pad,
        footFrac: style.foot,
        cw: cw,
        ch: ch,
        zOrder: z,
      ),
    );
  }
  return result;
}

List<SharePhotoSlot> _polaroidDeskPhotoSlots(double cw, double ch, int count, _Style style) {
  final lipM = -0.3602 * (ch / 1728) / (cw / 1152);
  final lipB = 435.8 * (ch / 1728);
  const tossed = <List<_Slot>>[
    [],
    [_Slot(0.74, 0.66, 0.44, 0.08)],
    [
      _Slot(0.76, 0.50, 0.40, 0.11),
      _Slot(0.32, 0.74, 0.46, -0.07),
    ],
  ];
  final extra = tossed[count - 1];
  final order = extra.length == 2 ? const [1, 0] : List<int>.generate(extra.length, (i) => i);
  final result = <SharePhotoSlot>[];
  var z = 0;
  for (final slotIndex in order) {
    final slot = extra[slotIndex];
    final photoIndex = slotIndex + 1;
    final pw = slot.w * cw;
    final ph = pw * 1.22;
    result.add(
      _polaroidWindowSlot(
        photoIndex: photoIndex,
        cardCenterX: slot.x * cw,
        cardCenterY: slot.y * ch,
        pw: pw,
        ph: ph,
        rot: slot.rot,
        padFrac: style.pad,
        footFrac: style.foot,
        cw: cw,
        ch: ch,
        zOrder: z++,
      ),
    );
  }
  // First photo emerging from camera lip.
  final pw = cw * 0.38;
  final ph = pw * 1.22;
  final rot = math.atan(lipM);
  final anchorX = cw * 0.25;
  final anchorY = lipM * anchorX + lipB;
  final tuck = ph * 0.042;
  final sinR = math.sin(rot);
  final cosR = math.cos(rot);
  final cx = anchorX - (ph / 2 + tuck) * sinR;
  final cy = anchorY + (ph / 2) * cosR - tuck * cosR;
  result.add(
    _polaroidWindowSlot(
      photoIndex: 0,
      cardCenterX: cx,
      cardCenterY: cy,
      pw: pw,
      ph: ph,
      rot: rot,
      padFrac: style.pad,
      footFrac: style.foot,
      cw: cw,
      ch: ch,
      zOrder: z++,
    ),
  );
  return result;
}

List<SharePhotoSlot> _galleryPhotoSlots(double cw, double ch, int count) {
  final place = _occupiedSpots(count);
  final result = <SharePhotoSlot>[];
  for (var i = 0; i < place.length; i++) {
    final spot = _gallerySpots[place[i]];
    final mark = count >= 2 ? i == 1 : true;
    final pw = spot.w * cw;
    final ph = pw * 1.12;
    final edge = pw * 0.028;
    final mat = pw * 0.05;
    final bottom = mark ? pw * 0.11 : mat;
    final winW = pw - (edge + mat) * 2;
    final winH = ph - edge - mat - bottom;
    final localCy = (edge + mat - bottom) / 2;
    result.add(
      SharePhotoSlot(
        photoIndex: i,
        centerX: (spot.x * cw) / cw,
        centerY: (spot.y * ch + localCy) / ch,
        width: winW / cw,
        height: winH / ch,
        rotation: 0,
        zOrder: i,
      ),
    );
  }
  return result;
}

List<SharePhotoSlot> _framesPhotoSlots(double cw, double ch, int count) {
  final place = _occupiedSpots(count);
  final result = <SharePhotoSlot>[];
  for (var i = 0; i < place.length; i++) {
    final pts = _frameOpening(place[i], cw, ch);
    final tl = pts[0];
    final tr = pts[1];
    final br = pts[2];
    final bl = pts[3];
    final center = (tl + tr + br + bl) / 4.0;
    final topEdge = tr - tl;
    final leftEdge = bl - tl;
    final w = (topEdge.distance + (br - bl).distance) / 2.0;
    final h = (leftEdge.distance + (br - tr).distance) / 2.0;
    final rot = math.atan2(topEdge.dy, topEdge.dx);
    result.add(
      SharePhotoSlot(
        photoIndex: i,
        centerX: center.dx / cw,
        centerY: center.dy / ch,
        width: w / cw,
        height: h / ch,
        rotation: rot,
        zOrder: i,
        quad: [
          Offset(tl.dx / cw, tl.dy / ch),
          Offset(tr.dx / cw, tr.dy / ch),
          Offset(br.dx / cw, br.dy / ch),
          Offset(bl.dx / cw, bl.dy / ch),
        ],
      ),
    );
  }
  return result;
}

List<SharePhotoSlot> _filmPhotoSlots(double cw, double ch, int count) {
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
  final place = _occupiedSpots(count);

  final result = <SharePhotoSlot>[];
  for (var i = 0; i < place.length; i++) {
    final gateIndex = place[i];
    final rect = Rect.fromLTWH(stripX + rebate, top + gateIndex * pitch, frameW, frameH);
    final dx = rect.center.dx - pivot.dx;
    final dy = rect.center.dy - pivot.dy;
    final worldCx = pivot.dx + dx * cosA - dy * sinA;
    final worldCy = pivot.dy + dx * sinA + dy * cosA;
    result.add(
      SharePhotoSlot(
        photoIndex: i,
        centerX: worldCx / cw,
        centerY: worldCy / ch,
        width: frameW / cw,
        height: frameH / ch,
        rotation: angle,
        zOrder: i,
      ),
    );
  }
  return result;
}

List<SharePhotoSlot> _newspaperPhotoSlots(double cw, double ch, int count) {
  final rects = _newspaperPhotoRects(cw, ch, count);
  return [
    for (var i = 0; i < rects.length; i++)
      SharePhotoSlot(
        photoIndex: i,
        centerX: rects[i].center.dx / cw,
        centerY: rects[i].center.dy / ch,
        width: rects[i].width / cw,
        height: rects[i].height / ch,
        rotation: 0,
        zOrder: i,
        grayscale: true,
      ),
  ];
}

List<SharePhotoSlot> _collagePhotoSlots(double cw, double ch, int count) {
  final rects = _collagePhotoRects(cw, ch, count);
  return [
    for (var i = 0; i < rects.length; i++)
      SharePhotoSlot(
        photoIndex: i,
        centerX: rects[i].center.dx / cw,
        centerY: rects[i].center.dy / ch,
        width: rects[i].width / cw,
        height: rects[i].height / ch,
        rotation: 0,
        zOrder: i,
      ),
  ];
}
