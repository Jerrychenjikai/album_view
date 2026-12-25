part of 'share_card.dart';

void _pin(Canvas canvas, Color color, double pw, double ph) {
  final radius = pw * 0.032;
  canvas.save();
  canvas.translate(0, -ph / 2 + radius * 0.35);
  canvas.drawOval(
    Rect.fromCenter(center: Offset(radius * 0.35, radius * 0.8), width: radius * 1.9, height: radius * 1.1),
    Paint()..color = const Color(0x48000000),
  );
  canvas.drawCircle(Offset.zero, radius, Paint()..color = color);
  canvas.drawCircle(Offset(-radius * 0.28, -radius * 0.28), radius * 0.34, Paint()..color = const Color(0xB3FFFFFF));
  canvas.restore();
}

void _watermark(Canvas canvas, double y, double width, Color color, String watermark) {
  final size = (width * 0.062).clamp(20.0, 56.0);
  final painter = TextPainter(
    text: TextSpan(
      text: watermark,
      style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w600),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  );
  painter.layout(maxWidth: width * 0.92);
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
  final chinH = frame.bottom - window.bottom;
  final chinCenterY = window.bottom + chinH / 2;
  if (caption == null || caption.isEmpty) {
    if (mark) _watermark(canvas, chinCenterY, pw * 0.9, ink, watermark);
    return;
  }

  var captionMaxW = window.width;
  if (mark && watermark.isNotEmpty) {
    final wmSize = math.min(pw * 0.044, chinH * 0.26).clamp(18.0, 44.0);
    final wmPainter = TextPainter(
      text: TextSpan(
        text: watermark,
        style: TextStyle(
          color: ink.withValues(alpha: 0.72),
          fontSize: wmSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    );
    wmPainter.layout(maxWidth: window.width * 0.45);
    wmPainter.paint(canvas, Offset(window.right - wmPainter.width, chinCenterY - wmPainter.height / 2));
    captionMaxW = math.max(0.0, window.width - wmPainter.width - pw * 0.04);
  }

  if (captionMaxW <= 0) return;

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

  // Corners on the Polaroid border:
  // 0: bottom-right chin, 1: bottom-left chin, 2: top-right corner, 3: top-left corner.
  // Keeps clear of top-center pushpins and bottom-center watermarks.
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

/// Draws holiday stickers on non-Polaroid templates (`gallery`, `frames`,
/// `film`, `newspaper`, `collage`).
///
/// To prevent stickers from overlapping across tight layouts, randomly picks
/// ONE eligible photo (that falls on a holiday) and places stickers on TWO
/// randomly chosen distinct corners of that photo.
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
  final corners = _slotCornersPx(pickedSlot, cw, ch);
  final slotCenter = Offset(pickedSlot.centerX * cw, pickedSlot.centerY * ch);

  // Pick 2 distinct corners out of 4 (0: TL, 1: TR, 2: BR, 3: BL).
  final firstCorner = (unitHash('$groupSeed-c1') * 4).floor().clamp(0, 3);
  final step = 1 + (unitHash('$groupSeed-c2') * 3).floor().clamp(0, 2);
  final secondCorner = (firstCorner + step) % 4;
  final chosenCorners = [firstCorner, secondCorner];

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

List<Offset> _slotCornersPx(SharePhotoSlot slot, double cw, double ch) {
  final quad = slot.quad;
  if (quad != null && quad.length == 4) {
    return [for (final pt in quad) Offset(pt.dx * cw, pt.dy * ch)];
  }
  final cx = slot.centerX * cw;
  final cy = slot.centerY * ch;
  final hw = (slot.width * cw) / 2;
  final hh = (slot.height * ch) / 2;
  final cosR = math.cos(slot.rotation);
  final sinR = math.sin(slot.rotation);
  Offset corner(double lx, double ly) => Offset(
        cx + lx * cosR - ly * sinR,
        cy + lx * sinR + ly * cosR,
      );
  return [
    corner(-hw, -hh),
    corner(hw, -hh),
    corner(hw, hh),
    corner(-hw, hh),
  ];
}

void _paintPolaroid(
  Canvas canvas,
  double pw,
  double ph,
  ui.Image photo,
  _Style style,
  Color? pin,
  bool mark,
  bool castShadow,
  ui.Image? grain,
  String watermark, {
  _ShareSticker? sticker,
  _ShareCaption? caption,
  bool avoidTopSticker = false,
}) {
  final pad = pw * style.pad;
  final bottom = ph * style.foot;
  final frame = Rect.fromCenter(center: Offset.zero, width: pw, height: ph);
  if (castShadow) {
    final shadow = Paint()
      ..color = const Color(0x59000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 32);
    canvas.drawRRect(
      RRect.fromRectAndRadius(frame.shift(const Offset(8, 24)), const Radius.circular(10)),
      shadow,
    );
  }
  final fill = Paint();
  final end = style.frameEnd;
  if (end != null) {
    fill.shader = ui.Gradient.linear(frame.topLeft, frame.bottomRight, [style.frame, end]);
  } else {
    fill.color = style.frame;
  }
  canvas.drawRRect(RRect.fromRectAndRadius(frame, const Radius.circular(8)), fill);
  final window = Rect.fromLTWH(
    frame.left + pad,
    frame.top + pad,
    frame.width - pad * 2,
    frame.height - pad - bottom,
  );
  canvas.save();
  canvas.clipRRect(RRect.fromRectAndRadius(window, const Radius.circular(4)));
  final scale = math.max(window.width / photo.width, window.height / photo.height);
  final dw = photo.width * scale;
  final dh = photo.height * scale;
  final dest = Rect.fromCenter(center: window.center, width: dw, height: dh);
  canvas.drawImageRect(
    photo,
    Rect.fromLTWH(0, 0, photo.width.toDouble(), photo.height.toDouble()),
    dest,
    Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = ColorFilter.matrix(_saturation(style.saturate)),
  );
  canvas.restore();
  _paintPolaroidChin(canvas, frame, window, pw, style.ink, mark, watermark, caption);
  if (style.grain > 0) {
    canvas.drawRect(
      window,
      Paint()
        ..blendMode = BlendMode.multiply
        ..color = const Color(0x47E6D3B0),
    );
    final speckle = grain;
    if (speckle != null) {
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(frame, const Radius.circular(10)));
      final paint = Paint()
        ..blendMode = BlendMode.overlay
        ..color = Color.fromRGBO(255, 255, 255, style.grain);
      final multiply = Paint()
        ..blendMode = BlendMode.multiply
        ..color = Color.fromRGBO(255, 255, 255, style.grain * 0.55);
      for (var y = frame.top; y < frame.bottom; y += speckle.height.toDouble()) {
        for (var x = frame.left; x < frame.right; x += speckle.width.toDouble()) {
          canvas.drawImage(speckle, Offset(x, y), paint);
          canvas.drawImage(speckle, Offset(x, y), multiply);
        }
      }
      canvas.restore();
    }
  }
  if (pin != null) _pin(canvas, pin, pw, ph);
  if (sticker != null) _drawHolidaySticker(canvas, pw, ph, sticker, avoidTop: avoidTopSticker);
}

void _blitLie(Canvas canvas, ui.Image source, double pitch) {
  final w = source.width.toDouble();
  final h = source.height.toDouble();
  final topScale = 1 - pitch;
  final destH = h * (1 - pitch * 0.62);
  canvas.drawOval(
    Rect.fromCenter(center: Offset(0, destH * 0.36), width: w * 0.72, height: destH * 0.14),
    Paint()..color = const Color(0x48242810),
  );
  const strips = 32;
  final paint = Paint()..filterQuality = FilterQuality.medium;
  for (var i = 0; i < strips; i++) {
    final t0 = i / strips;
    final mid = topScale + (1 - topScale) * (t0 + 0.5 / strips);
    final dw = w * mid;
    final sy = t0 * h;
    final sh = math.min(h / strips + 1.5, h - sy);
    final dy = -destH / 2 + destH * t0;
    final dh = destH / strips + 0.75;
    canvas.drawImageRect(source, Rect.fromLTWH(0, sy, w, sh), Rect.fromLTWH(-dw / 2, dy, dw, dh), paint);
  }
}

Future<void> _polaroid(
  Canvas canvas,
  double cw,
  double ch,
  ui.Image photo,
  _Slot slot,
  _Style style,
  Color? pin,
  ui.Image? grain,
  String watermark, {
  _ShareSticker? sticker,
  _ShareCaption? caption,
}) async {
  final pw = slot.w * cw;
  final ph = pw * 1.22;
  if (style.lie > 0) {
    final width = pw.ceil();
    final height = ph.ceil();
    final recorder = ui.PictureRecorder();
    final local = Canvas(recorder);
    local.translate(width / 2, height / 2);
    _paintPolaroid(
      local,
      pw,
      ph,
      photo,
      style,
      pin,
      slot.mark,
      false,
      grain,
      watermark,
      sticker: sticker,
      caption: caption,
    );
    final picture = recorder.endRecording();
    final raster = await picture.toImage(width, height);
    picture.dispose();
    canvas.save();
    canvas.translate(slot.x * cw, slot.y * ch);
    canvas.rotate(slot.rot);
    _blitLie(canvas, raster, style.lie);
    canvas.restore();
    raster.dispose();
    return;
  }
  canvas.save();
  canvas.translate(slot.x * cw, slot.y * ch);
  canvas.rotate(slot.rot);
  _paintPolaroid(
    canvas,
    pw,
    ph,
    photo,
    style,
    pin,
    slot.mark,
    true,
    grain,
    watermark,
    sticker: sticker,
    caption: caption,
  );
  canvas.restore();
}

Future<void> _paintPrints(
  Canvas canvas,
  double cw,
  double ch,
  List<ui.Image> photos,
  _Style style,
  ui.Image? grain,
  String watermark, {
  List<_ShareSticker?> stickers = const [],
  List<_ShareCaption> captions = const [],
}) async {
  final slots = style.layouts[photos.length - 1];
  final order = photos.length == 3 ? [0, 2, 1] : List<int>.generate(photos.length, (index) => index);
  for (final index in order) {
    final sticker = index < stickers.length ? stickers[index] : null;
    final caption = index < captions.length ? captions[index] : null;
    await _polaroid(
      canvas,
      cw,
      ch,
      photos[index],
      slots[index],
      style,
      style.pins ? _pins[index % _pins.length] : null,
      grain,
      watermark,
      sticker: sticker,
      caption: caption,
    );
  }
}
