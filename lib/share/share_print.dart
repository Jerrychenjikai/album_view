part of 'share_card.dart';

/// Shared drawing primitives for the unified share template engine:
/// - Quad-warp photo placement (`_drawIntoQuad`, `_warmPhoto`)
/// - Polaroid border, chin captions, pushpins, and film grain
/// - Holiday sticker placement (Polaroid border & non-Polaroid random corners)
const List<Color> _pins = [Color(0xFFE24B4B), Color(0xFF3B6FE0), Color(0xFFF0C43A)];

ui.Image? _grainCache;

Future<ui.Image> _grainImage() async {
  final cached = _grainCache;
  if (cached != null) return cached;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final random = math.Random(7);
  final paint = Paint();
  for (var i = 0; i < 1800; i++) {
    final tone = random.nextDouble() < 0.035 ? 78 + random.nextInt(40) : 110 + random.nextInt(130);
    paint.color = Color.fromARGB(255, tone, tone, tone);
    canvas.drawCircle(
      Offset(random.nextDouble() * 180, random.nextDouble() * 180),
      0.25 + random.nextDouble() * 0.55,
      paint,
    );
  }
  for (var i = 0; i < 10; i++) {
    paint.color = random.nextBool() ? const Color(0x28903E20) : const Color(0x33ECD6AA);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(random.nextDouble() * 180, random.nextDouble() * 180),
        width: 2 + random.nextDouble() * 8,
        height: 1.2 + random.nextDouble() * 4,
      ),
      paint,
    );
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(180, 180);
  picture.dispose();
  _grainCache = image;
  return image;
}

class _Quad {
  final Offset tl;
  final Offset tr;
  final Offset br;
  final Offset bl;

  const _Quad(this.tl, this.tr, this.br, this.bl);
}

/// One 2×2 map of a rectangle onto a parallelogram that covers [opening].
_Quad _coveringPara(List<Offset> opening) {
  final tl = opening[0];
  final tr = opening[1];
  final bl = opening[3];
  final ex = tr.dx - tl.dx;
  final ey = tr.dy - tl.dy;
  final fx = bl.dx - tl.dx;
  final fy = bl.dy - tl.dy;
  final det = ex * fy - ey * fx;
  var scale = 1.0;
  for (final point in opening) {
    final vx = point.dx - tl.dx;
    final vy = point.dy - tl.dy;
    final u = (vx * fy - vy * fx) / det;
    final v = (ex * vy - ey * vx) / det;
    scale = math.max(scale, math.max((u - 0.5).abs() * 2, (v - 0.5).abs() * 2));
  }
  scale *= 1.012;
  final center = Offset((tr.dx + bl.dx) / 2, (tr.dy + bl.dy) / 2);
  Offset grow(Offset point) => center + (point - center) * scale;
  final gtl = grow(tl);
  final gtr = grow(tr);
  final gbl = grow(bl);
  return _Quad(gtl, gtr, gtr + gbl - gtl, gbl);
}

Future<ui.Image> _warmPhoto(ui.Image photo, double saturate, double warm, {double maxW = 1920.0}) async {
  final scale = photo.width > maxW ? maxW / photo.width : 1.0;
  final dw = math.max(2.0, photo.width * scale);
  final dh = math.max(2.0, photo.height * scale);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawImageRect(
    photo,
    Rect.fromLTWH(0, 0, photo.width.toDouble(), photo.height.toDouble()),
    Rect.fromLTWH(0, 0, dw, dh),
    Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = ColorFilter.matrix(_saturation(saturate)),
  );
  if (warm > 0) {
    final bounds = Rect.fromLTWH(0, 0, dw, dh);
    canvas.saveLayer(bounds, Paint()..blendMode = BlendMode.softLight);
    canvas.drawRect(bounds, Paint()..color = Color.fromRGBO(255, 168, 64, warm));
    canvas.restore();
    canvas.saveLayer(bounds, Paint()..blendMode = BlendMode.multiply);
    canvas.drawRect(bounds, Paint()..color = Color.fromRGBO(255, 214, 160, math.min(0.28, warm * 0.4)));
    canvas.restore();
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(dw.ceil(), dh.ceil());
  picture.dispose();
  return image;
}

/// Unified 4-corner quad photo renderer used by ALL share templates.
void _drawIntoQuad(
  Canvas canvas,
  ui.Image source,
  List<Offset> opening, {
  double saturate = 1.0,
  Color? multiplyTint,
  ui.Image? grain,
  double grainAmount = 0,
}) {
  final para = _coveringPara(opening);
  final tl = para.tl;
  final tr = para.tr;
  final bl = para.bl;
  final sw = source.width.toDouble();
  final sh = source.height.toDouble();
  final destW = (tr - tl).distance;
  final destH = (bl - tl).distance;
  final cover = math.max(destW / sw, destH / sh);
  final cropW = destW / cover;
  final cropH = destH / cover;
  final sx = (sw - cropW) / 2;
  final sy = (sh - cropH) / 2;
  final a = (tr.dx - tl.dx) / cropW;
  final b = (tr.dy - tl.dy) / cropW;
  final c = (bl.dx - tl.dx) / cropH;
  final d = (bl.dy - tl.dy) / cropH;
  final e = tl.dx - a * sx - c * sy;
  final f = tl.dy - b * sx - d * sy;

  final clipPath = Path()
    ..moveTo(opening[0].dx, opening[0].dy)
    ..lineTo(opening[1].dx, opening[1].dy)
    ..lineTo(opening[2].dx, opening[2].dy)
    ..lineTo(opening[3].dx, opening[3].dy)
    ..close();

  canvas.save();
  canvas.clipPath(clipPath);
  canvas.save();
  canvas.transform(Float64List.fromList([
    a, b, 0, 0,
    c, d, 0, 0,
    0, 0, 1, 0,
    e, f, 0, 1,
  ]));
  final paint = Paint()..filterQuality = FilterQuality.medium;
  if ((saturate - 1.0).abs() > 1e-4) {
    paint.colorFilter = ColorFilter.matrix(_saturation(saturate));
  }
  canvas.drawImageRect(
    source,
    Rect.fromLTWH(sx, sy, cropW, cropH),
    Rect.fromLTWH(sx, sy, cropW, cropH),
    paint,
  );
  canvas.restore();

  final bounds = clipPath.getBounds();
  if (multiplyTint != null) {
    canvas.drawRect(
      bounds,
      Paint()
        ..color = multiplyTint
        ..blendMode = BlendMode.multiply,
    );
  }
  if (grain != null && grainAmount > 0) {
    _filmGrain(canvas, bounds, grain, grainAmount);
  }
  canvas.restore();
}

void _frameCaption(Canvas canvas, double cw, double ch, String watermark) {
  final size = (cw * 0.016).clamp(28.0, 56.0);
  final painter = TextPainter(
    text: TextSpan(
      text: watermark,
      style: TextStyle(color: const Color(0xE6F3DCB0), fontSize: size, fontWeight: FontWeight.w600),
    ),
    textDirection: TextDirection.ltr,
  );
  painter.layout();
  painter.paint(canvas, Offset(cw * 0.51 - painter.width / 2, ch * 0.8 - painter.height / 2));
}

void _pin(Canvas canvas, Color color, double pw, double ph) {
  final r = pw * 0.032;
  final y = -ph / 2 + pw * 0.038;
  canvas.drawCircle(
    Offset(3, y + 6),
    r * 1.15,
    Paint()
      ..color = const Color(0x52000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
  );
  canvas.drawCircle(Offset(0, y), r, Paint()..color = color);
  canvas.drawCircle(Offset(-r * 0.28, y - r * 0.28), r * 0.32, Paint()..color = const Color(0x8CFFFFFF));
}

void _watermark(Canvas canvas, double y, double width, Color color, String text) {
  final size = (width * 0.068).clamp(22.0, 64.0);
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w600, letterSpacing: size * 0.08),
    ),
    textDirection: TextDirection.ltr,
  );
  painter.layout();
  painter.paint(canvas, Offset(-painter.width / 2, y - painter.height / 2));
}

void _paintPolaroidChin(
  Canvas canvas,
  Rect frame,
  Rect window,
  double pw,
  Color ink,
  bool mark,
  String watermark,
  _ShareCaption? caption,
) {
  final chinTop = window.bottom;
  final chinBottom = frame.bottom;
  final chinH = chinBottom - chinTop;
  final chinCenterY = chinTop + chinH / 2;

  if (caption == null || caption.isEmpty) {
    if (mark) _watermark(canvas, chinCenterY, pw, ink, watermark);
    return;
  }

  var captionMaxW = window.width;
  if (mark && watermark.isNotEmpty) {
    final wmSize = (pw * 0.044).clamp(18.0, 44.0);
    final wmPainter = TextPainter(
      text: TextSpan(
        text: watermark,
        style: TextStyle(
          color: ink.withValues(alpha: 0.72),
          fontSize: wmSize,
          fontWeight: FontWeight.w600,
          letterSpacing: wmSize * 0.05,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    );
    wmPainter.layout();
    wmPainter.paint(canvas, Offset(window.right - wmPainter.width, chinCenterY - wmPainter.height / 2));
    captionMaxW = math.max(window.width * 0.45, window.width - wmPainter.width - pw * 0.03);
  }

  final isHandwriting = caption.fontFamily != null;
  final timeSize = math
      .min(pw * (isHandwriting ? 0.072 : 0.062), chinH * (isHandwriting ? 0.38 : 0.32))
      .clamp(20.0, isHandwriting ? 72.0 : 60.0);
  final locSize = math
      .min(pw * (isHandwriting ? 0.062 : 0.054), chinH * (isHandwriting ? 0.32 : 0.28))
      .clamp(18.0, isHandwriting ? 60.0 : 52.0);
  final timeLineH = timeSize * 1.15;
  final locLineH = locSize * 1.2;
  final topY = chinCenterY - (timeLineH + locLineH) / 2;

  if (caption.time.isNotEmpty) {
    final timePainter = TextPainter(
      text: TextSpan(
        text: caption.time,
        style: TextStyle(
          color: ink,
          fontFamily: caption.fontFamily,
          fontSize: timeSize,
          height: 1.15,
          fontWeight: isHandwriting ? FontWeight.w400 : FontWeight.w600,
          letterSpacing: 0.4,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    );
    timePainter.layout(maxWidth: captionMaxW);
    timePainter.paint(canvas, Offset(window.left, topY));
  }

  if (caption.location.isNotEmpty) {
    final locPainter = TextPainter(
      text: TextSpan(
        text: caption.location,
        style: TextStyle(
          color: ink.withValues(alpha: 0.72),
          fontFamily: caption.fontFamily,
          fontSize: locSize,
          height: 1.2,
          fontWeight: isHandwriting ? FontWeight.w400 : FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    );
    locPainter.layout(maxWidth: captionMaxW);
    locPainter.paint(canvas, Offset(window.left, topY + timeLineH));
  }
}

void _paintPolaroidBack(
  Canvas canvas,
  double pw,
  double ph,
  SharePolaroidStyle pStyle,
  bool mark,
  String watermark, {
  _ShareCaption? caption,
}) {
  final pad = pw * pStyle.pad;
  final bottom = ph * pStyle.foot;
  final frame = Rect.fromCenter(center: Offset.zero, width: pw, height: ph);
  final shadow = Paint()
    ..color = const Color(0x59000000)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 32);
  canvas.drawRRect(
    RRect.fromRectAndRadius(frame.shift(const Offset(8, 24)), const Radius.circular(10)),
    shadow,
  );
  final fill = Paint();
  final end = pStyle.frameEnd;
  if (end != null) {
    fill.shader = ui.Gradient.linear(frame.topLeft, frame.bottomRight, [pStyle.frame, end]);
  } else {
    fill.color = pStyle.frame;
  }
  canvas.drawRRect(RRect.fromRectAndRadius(frame, const Radius.circular(8)), fill);
  final window = Rect.fromLTWH(
    frame.left + pad,
    frame.top + pad,
    frame.width - pad * 2,
    frame.height - pad - bottom,
  );
  _paintPolaroidChin(canvas, frame, window, pw, pStyle.ink, mark, watermark, caption);
}

void _paintPolaroidForeground(
  Canvas canvas,
  double pw,
  double ph,
  SharePolaroidStyle pStyle,
  double grainAmount,
  Color? pin,
  ui.Image? grain, {
  _ShareSticker? sticker,
  bool avoidTopSticker = false,
  bool applyGrain = true,
}) {
  final pad = pw * pStyle.pad;
  final bottom = ph * pStyle.foot;
  final frame = Rect.fromCenter(center: Offset.zero, width: pw, height: ph);
  final window = Rect.fromLTWH(
    frame.left + pad,
    frame.top + pad,
    frame.width - pad * 2,
    frame.height - pad - bottom,
  );
  if (applyGrain && grainAmount > 0) {
    canvas.drawRect(
      window,
      Paint()
        ..blendMode = BlendMode.multiply
        ..color = const Color(0x47E6D3B0),
    );
    if (grain != null) {
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(frame, const Radius.circular(10)));
      final paint = Paint()
        ..blendMode = BlendMode.overlay
        ..color = Color.fromRGBO(255, 255, 255, grainAmount);
      final multiply = Paint()
        ..blendMode = BlendMode.multiply
        ..color = Color.fromRGBO(255, 255, 255, grainAmount * 0.55);
      for (var y = frame.top; y < frame.bottom; y += grain.height.toDouble()) {
        for (var x = frame.left; x < frame.right; x += grain.width.toDouble()) {
          canvas.drawImage(grain, Offset(x, y), paint);
          canvas.drawImage(grain, Offset(x, y), multiply);
        }
      }
      canvas.restore();
    }
  }
  if (pin != null) _pin(canvas, pin, pw, ph);
  if (sticker != null) _drawHolidaySticker(canvas, pw, ph, sticker, avoidTop: avoidTopSticker);
}

void _drawHolidaySticker(
  Canvas canvas,
  double pw,
  double ph,
  _ShareSticker sticker, {
  bool avoidTop = false,
}) {
  final image = sticker.image;
  if (image.width <= 0 || image.height <= 0) return;

  final maxDim = pw * 0.20;
  final scale = maxDim / math.max(image.width, image.height);
  final sw = image.width * scale;
  final sh = image.height * scale;

  final frame = Rect.fromCenter(center: Offset.zero, width: pw, height: ph);
  final slotCount = avoidTop ? 2 : 4;
  final corner = (unitHash('${sticker.seed}-share-corner') * slotCount).floor().clamp(0, slotCount - 1);
  final jitterX = (unitHash('${sticker.seed}-share-jx') - 0.5) * pw * 0.04;
  final jitterY = (unitHash('${sticker.seed}-share-jy') - 0.5) * ph * 0.025;
  final tilt = (unitHash('${sticker.seed}-share-tilt') - 0.5) * 0.36;

  late final Offset center;
  switch (corner) {
    case 0:
      center = Offset(frame.right - sw * 0.58 + jitterX, frame.bottom - sh * 0.56 + jitterY);
    case 1:
      center = Offset(frame.left + sw * 0.58 + jitterX, frame.bottom - sh * 0.56 + jitterY);
    case 2:
      center = Offset(frame.right - sw * 0.52 + jitterX, frame.top + sh * 0.52 + jitterY);
    default:
      center = Offset(frame.left + sw * 0.52 + jitterX, frame.top + sh * 0.52 + jitterY);
  }

  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.rotate(tilt);
  canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    Rect.fromCenter(center: Offset.zero, width: sw, height: sh),
    Paint()..filterQuality = FilterQuality.high,
  );
  canvas.restore();
}

/// Draws holiday stickers on templates with `hasPolaroidBorder == false`.
///
/// Picks ONE eligible photo randomly and places stickers on TWO randomly chosen
/// distinct corners of that photo's 4-corner quad to prevent overlap.
void _paintNonPolaroidCornerStickers(
  Canvas canvas,
  double cw,
  double ch,
  String styleId,
  int photoCount,
  List<_ShareSticker?> stickers,
) {
  if (photoCount <= 0 || stickers.isEmpty) return;
  final candidates = <int>[
    for (var i = 0; i < math.min(photoCount, stickers.length); i++)
      if (stickers[i] != null) i,
  ];
  if (candidates.isEmpty) return;

  final slots = sharePhotoSlots(styleId: styleId, photoCount: photoCount);
  if (slots.isEmpty) return;

  final groupSeed = '$styleId-${candidates.map((i) => stickers[i]!.seed).join('|')}';
  final pickIdx = candidates[(unitHash('$groupSeed-pick') * candidates.length).floor().clamp(0, candidates.length - 1)];

  SharePhotoSlot? pickedSlot;
  for (final slot in slots) {
    if (slot.photoIndex == pickIdx) {
      pickedSlot = slot;
      break;
    }
  }
  if (pickedSlot == null) return;

  final sticker = stickers[pickIdx]!;
  final corners = [for (final pt in pickedSlot.quad) Offset(pt.dx * cw, pt.dy * ch)];
  final slotCenter = Offset(pickedSlot.centerX * cw, pickedSlot.centerY * ch);

  final firstCorner = (unitHash('$groupSeed-c1') * 4).floor().clamp(0, 3);
  final step = 1 + (unitHash('$groupSeed-c2') * 3).floor().clamp(0, 2);
  final chosenCorners = [firstCorner, (firstCorner + step) % 4];

  final winW = pickedSlot.width * cw;
  final winH = pickedSlot.height * ch;
  final shortSide = math.min(winW, winH);
  final maxDim = (shortSide * 0.24).clamp(cw * 0.048, cw * 0.115);

  final images = [sticker.image, sticker.secondImage ?? sticker.image];
  for (var k = 0; k < 2; k++) {
    final img = images[k];
    if (img.width <= 0 || img.height <= 0) continue;
    final scale = maxDim / math.max(img.width, img.height);
    final sw = img.width * scale;
    final sh = img.height * scale;

    final corner = corners[chosenCorners[k]];
    final inward = slotCenter - corner;
    final inwardLen = inward.distance;
    final nudge = inwardLen > 1e-3 ? (inward / inwardLen) * (math.min(sw, sh) * 0.14) : Offset.zero;
    final cx = (corner.dx + nudge.dx).clamp(sw * 0.55, cw - sw * 0.55);
    final cy = (corner.dy + nudge.dy).clamp(sh * 0.55, ch - sh * 0.55);
    final tilt = pickedSlot.rotation + (unitHash('$groupSeed-tilt-$k') - 0.5) * 0.42;

    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(tilt);
    canvas.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      Rect.fromCenter(center: Offset.zero, width: sw, height: sh),
      Paint()..filterQuality = FilterQuality.high,
    );
    canvas.restore();
  }
}
