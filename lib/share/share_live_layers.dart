part of 'share_card.dart';

/// One Live Photo video slot paired with the transparent foreground PNG drawn
/// directly on top of that slot's video (its own border details/pins/stickers
/// plus any upper cards' borders, shadows, captions, stickers, or static photos).
class ShareLiveLayer {
  final SharePhotoSlot slot;
  final Uint8List overlayPng;

  const ShareLiveLayer({required this.slot, required this.overlayPng});
}

/// Multi-layer share card assets used for both live preview in `ShareSheet`
/// and native Live Photo video composition (iOS `AppDelegate.swift` and
/// Android `LivePhotoComposer.kt`).
///
/// Rendering order (100% identical to static `composeShareCard`):
/// 1. [basePng] — background + all static content beneath the first Live Photo
/// 2. For each layer in [liveLayers] (already sorted by `slot.zOrder`):
///    a. Live Photo video transformed & clipped into `layer.slot`
///    b. `layer.overlayPng` (transparent PNG) composited directly on top
class ShareCardLayers {
  final Uint8List basePng;
  final List<ShareLiveLayer> liveLayers;

  const ShareCardLayers({required this.basePng, required this.liveLayers});
}

/// Renders a share card split into transparent PNG layers around each Live Photo
/// in [livePhotoIndices] so that Polaroid borders, drop shadows, pushpins,
/// holiday stickers, captions, and overlapping upper cards always occlude
/// lower-layer Live Photo videos with pixel-exact fidelity.
///
/// NOTE: Whenever any share template layout changes (`share_desk.dart`,
/// `share_board.dart`, `share_gallery.dart`, `share_album.dart`,
/// `share_frames.dart`, `share_film.dart`, `share_polaroid.dart`,
/// `share_newspaper.dart`, `share_collage.dart`), keep this
/// file, `share_layout_slots.dart`, `ios/Runner/AppDelegate.swift`, and
/// `android/app/src/main/kotlin/com/JikaiChen/album_viewer/LivePhotoComposer.kt`
/// in sync.
Future<ShareCardLayers> composeShareCardLayers(
  List<Uint8List> photos, {
  required Set<int> livePhotoIndices,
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
}) async {
  final style = _styles[styleId];
  if (style == null) throw StateError('还没有这个风格');

  final decoded = <ui.Image>[];
  final stickers = <_ShareSticker?>[];
  final captions = <_ShareCaption>[];
  final limit = math.min(3, photos.length);
  for (var i = 0; i < limit; i++) {
    final image = await _decode(photos[i]);
    if (image == null) continue;
    decoded.add(image);
    final date = photoDates != null && i < photoDates.length ? photoDates[i] : null;
    final location = photoLocations != null && i < photoLocations.length ? (photoLocations[i]?.trim() ?? '') : '';
    captions.add(
      _ShareCaption(
        time: sharePolaroidTimeLabel(date, languageCode: languageCode, dateFormat: dateFormat),
        location: location,
        fontFamily: captionFont.fontFamily,
      ),
    );
    if (showHolidayStickers) {
      final seed = (photoSeeds != null && i < photoSeeds.length && photoSeeds[i].isNotEmpty)
          ? photoSeeds[i]
          : 'share-$i-${date?.toIso8601String() ?? ''}';
      stickers.add(await _loadShareSticker(date, seed: seed));
    } else {
      stickers.add(null);
    }
  }

  late final double cw;
  late final double ch;
  ui.Image? backImage;
  if (style.film) {
    cw = _filmW;
    ch = _filmH;
  } else if (style.collage) {
    cw = _collageW;
    ch = _collageH;
  } else {
    final back = await _background(style.asset);
    backImage = back;
    cw = back.width.toDouble();
    ch = back.height.toDouble();
  }

  final maxSide = math.max(cw, ch);
  final scale = (maxDimension > 0 && maxSide > maxDimension) ? maxDimension / maxSide : 1.0;
  final outW = math.max(1, (cw * scale).round());
  final outH = math.max(1, (ch * scale).round());

  final allSlots = sharePhotoSlots(styleId: styleId, photoCount: decoded.length)
    ..sort((a, b) => a.zOrder.compareTo(b.zOrder));
  final liveSlots = [
    for (final slot in allSlots)
      if (livePhotoIndices.contains(slot.photoIndex)) slot,
  ];

  Future<Uint8List> recordLayer(Future<void> Function(Canvas canvas) draw) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    if (scale < 1.0) canvas.scale(scale, scale);
    await draw(canvas);
    final picture = recorder.endRecording();
    final imgOut = await picture.toImage(outW, outH);
    picture.dispose();
    final png = await imgOut.toByteData(format: ui.ImageByteFormat.png);
    imgOut.dispose();
    if (png == null) return Uint8List(0);
    return png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
  }

  // Split painting into stages separated by each live slot's photo window:
  // stage 0 -> basePng (background + static content + first live photo's frame behind window)
  // stage k+1 -> overlayPng for liveSlots[k] (liveSlots[k]'s foreground/pin/sticker + upper content up to next live window)
  final stageCount = liveSlots.length + 1;
  final stagePainters = List<List<Future<void> Function(Canvas)>>.generate(stageCount, (_) => []);
  var currentStage = 0;

  void addStep(Future<void> Function(Canvas) step) => stagePainters[currentStage].add(step);
  void advanceAfterLiveWindow() {
    if (currentStage + 1 < stageCount) currentStage++;
  }

  final grain = (style.grain > 0 || style.film) ? await _grainImage() : null;
  final warmed = <ui.Image>[];

  if (style.film) {
    final stripW = cw * 0.4;
    addStep((canvas) async {
      canvas.drawRect(Rect.fromLTWH(0, 0, cw, ch), Paint()..color = _filmPaper);
      _filmStrip(canvas, cw, ch, -stripW * 0.62, stripW, decoded, style, grain!, true, 0.46, -0.11, watermark);
      _filmStrip(canvas, cw, ch, cw - stripW * 0.38, stripW, decoded, style, grain, true, -0.22, 0.13, watermark);
      _paintFilmCenterBase(canvas, cw, ch, stripW);
    });
    final place = _occupiedSpots(decoded.length);
    for (var i = 0; i < place.length; i++) {
      final gateIndex = place[i];
      final isLive = livePhotoIndices.contains(i);
      addStep((canvas) async {
        _paintFilmCenterGatePhoto(canvas, cw, ch, stripW, gateIndex, decoded[i], style, grain!);
      });
      if (isLive) advanceAfterLiveWindow();
    }
    addStep((canvas) async {
      _paintFilmCenterOverlay(canvas, cw, ch, stripW, decoded.length, watermark);
      _paintNonPolaroidCornerStickers(canvas, cw, ch, styleId, decoded.length, stickers);
    });
  } else if (style.polaroid) {
    final back = backImage!;
    addStep((canvas) async {
      canvas.drawImage(back, Offset.zero, Paint()..filterQuality = FilterQuality.medium);
    });
    _enqueuePolaroidDeskStages(
      cw: cw,
      ch: ch,
      photos: decoded,
      style: style,
      watermark: watermark,
      stickers: stickers,
      captions: captions,
      livePhotoIndices: livePhotoIndices,
      addStep: addStep,
      advanceAfterLiveWindow: advanceAfterLiveWindow,
    );
  } else if (style.gallery) {
    final back = backImage!;
    addStep((canvas) async {
      canvas.drawImage(back, Offset.zero, Paint()..filterQuality = FilterQuality.medium);
      for (final spot in _gallerySpots) {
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
    });
    final place = _occupiedSpots(decoded.length);
    for (var i = 0; i < place.length; i++) {
      final spot = _gallerySpots[place[i]];
      final slot = _Slot(spot.x, spot.y, spot.w, 0, mark: decoded.length >= 2 ? i == 1 : true);
      final isLive = livePhotoIndices.contains(i);
      addStep((canvas) async {
        _hung(canvas, cw, ch, decoded[i], slot, style, watermark);
      });
      if (isLive) advanceAfterLiveWindow();
    }
    addStep((canvas) async {
      _paintNonPolaroidCornerStickers(canvas, cw, ch, styleId, decoded.length, stickers);
    });
  } else if (style.frames) {
    final back = backImage!;
    addStep((canvas) async {
      canvas.drawImage(back, Offset.zero, Paint()..filterQuality = FilterQuality.medium);
    });
    final place = _occupiedSpots(decoded.length);
    final framePhotoMaxW = (1920.0 * scale).clamp(160.0, 1920.0);
    for (var i = 0; i < place.length; i++) {
      final opening = _frameOpening(place[i], cw, ch);
      final isLive = livePhotoIndices.contains(i);
      final graded = await _warmPhoto(decoded[i], style.saturate, style.warm, maxW: framePhotoMaxW);
      warmed.add(graded);
      addStep((canvas) async {
        _drawIntoQuad(canvas, graded, opening);
      });
      if (isLive) advanceAfterLiveWindow();
    }
    if (decoded.isNotEmpty) {
      addStep((canvas) async {
        _frameCaption(canvas, cw, ch, watermark);
        _paintNonPolaroidCornerStickers(canvas, cw, ch, styleId, decoded.length, stickers);
      });
    }
  } else if (style.newspaper) {
    final back = backImage!;
    addStep((canvas) async {
      canvas.drawImage(back, Offset.zero, Paint()..filterQuality = FilterQuality.medium);
    });
    final rects = _newspaperPhotoRects(cw, ch, decoded.length);
    for (var i = 0; i < rects.length; i++) {
      final isLive = livePhotoIndices.contains(i);
      final rect = rects[i];
      addStep((canvas) async {
        _paintNewspaperPhoto(canvas, decoded[i], rect, style);
      });
      if (isLive) advanceAfterLiveWindow();
    }
    addStep((canvas) async {
      _paintNonPolaroidCornerStickers(canvas, cw, ch, styleId, decoded.length, stickers);
    });
  } else if (style.collage) {
    addStep((canvas) async {
      canvas.drawRect(Rect.fromLTWH(0, 0, cw, ch), Paint()..color = _collagePaper);
    });
    final rects = _collagePhotoRects(cw, ch, decoded.length);
    for (var i = 0; i < rects.length; i++) {
      final isLive = livePhotoIndices.contains(i);
      final rect = rects[i];
      addStep((canvas) async {
        _paintCollagePhoto(canvas, decoded[i], rect, style);
      });
      if (isLive) advanceAfterLiveWindow();
    }
    if (decoded.isNotEmpty) {
      addStep((canvas) async {
        _paintCollageWatermark(canvas, cw, ch, style, watermark);
        _paintNonPolaroidCornerStickers(canvas, cw, ch, styleId, decoded.length, stickers);
      });
    }
  } else {
    // Print / Polaroid styles: desk, board, album.
    final back = backImage!;
    addStep((canvas) async {
      canvas.drawImage(back, Offset.zero, Paint()..filterQuality = FilterQuality.medium);
    });
    if (decoded.isNotEmpty) {
      final slots = style.layouts[decoded.length - 1];
      final order = decoded.length == 3 ? const [0, 2, 1] : List<int>.generate(decoded.length, (i) => i);
      for (final index in order) {
        final slot = slots[index];
        final pw = slot.w * cw;
        final ph = pw * 1.22;
        final pin = style.pins ? _pins[index % _pins.length] : null;
        final sticker = index < stickers.length ? stickers[index] : null;
        final caption = index < captions.length ? captions[index] : null;
        final isLive = livePhotoIndices.contains(index);

        addStep((canvas) async {
          canvas.save();
          canvas.translate(slot.x * cw, slot.y * ch);
          canvas.rotate(slot.rot);
          _paintPolaroidBackAndPhoto(
            canvas,
            pw,
            ph,
            decoded[index],
            style,
            slot.mark,
            true,
            watermark,
            caption: caption,
          );
          canvas.restore();
        });
        if (isLive) advanceAfterLiveWindow();
        addStep((canvas) async {
          canvas.save();
          canvas.translate(slot.x * cw, slot.y * ch);
          canvas.rotate(slot.rot);
          _paintPolaroidForeground(
            canvas,
            pw,
            ph,
            style,
            pin,
            grain,
            sticker: sticker,
            applyGrain: !isLive,
          );
          canvas.restore();
        });
      }
    }
  }

  final renderedStages = <Uint8List>[];
  for (final steps in stagePainters) {
    final png = await recordLayer((canvas) async {
      for (final step in steps) {
        await step(canvas);
      }
    });
    renderedStages.add(png);
  }

  for (final image in decoded) {
    image.dispose();
  }
  for (final image in warmed) {
    image.dispose();
  }

  final layers = <ShareLiveLayer>[
    for (var i = 0; i < liveSlots.length; i++)
      ShareLiveLayer(slot: liveSlots[i], overlayPng: renderedStages[i + 1]),
  ];
  return ShareCardLayers(basePng: renderedStages.first, liveLayers: layers);
}

void _enqueuePolaroidDeskStages({
  required double cw,
  required double ch,
  required List<ui.Image> photos,
  required _Style style,
  required String watermark,
  required List<_ShareSticker?> stickers,
  required List<_ShareCaption> captions,
  required Set<int> livePhotoIndices,
  required void Function(Future<void> Function(Canvas)) addStep,
  required VoidCallback advanceAfterLiveWindow,
}) {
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
  final extra = photos.isEmpty ? const <_Slot>[] : tossed[photos.length - 1];
  final order = extra.length == 2 ? const [1, 0] : List<int>.generate(extra.length, (i) => i);
  for (final slotIndex in order) {
    final slot = extra[slotIndex];
    final photoIndex = slotIndex + 1;
    final sticker = photoIndex < stickers.length ? stickers[photoIndex] : null;
    final caption = photoIndex < captions.length ? captions[photoIndex] : null;
    final pw = slot.w * cw;
    final ph = pw * 1.22;
    final isLive = livePhotoIndices.contains(photoIndex);
    addStep((canvas) async {
      canvas.save();
      canvas.translate(slot.x * cw, slot.y * ch);
      canvas.rotate(slot.rot);
      _paintPolaroidBackAndPhoto(canvas, pw, ph, photos[photoIndex], style, false, true, watermark, caption: caption);
      canvas.restore();
    });
    if (isLive) advanceAfterLiveWindow();
    addStep((canvas) async {
      canvas.save();
      canvas.translate(slot.x * cw, slot.y * ch);
      canvas.rotate(slot.rot);
      _paintPolaroidForeground(canvas, pw, ph, style, null, null, sticker: sticker);
      canvas.restore();
    });
  }
  if (photos.isNotEmpty) {
    final sticker = stickers.isNotEmpty ? stickers.first : null;
    final caption = captions.isNotEmpty ? captions.first : null;
    final pw = cw * 0.38;
    final ph = pw * 1.22;
    final rot = math.atan(lipM);
    final anchorX = cw * 0.25;
    final anchorY = lipM * anchorX + lipB;
    final tuck = ph * 0.042;
    final sinR = math.sin(rot);
    final cosR = math.cos(rot);
    final tx = anchorX - (ph / 2 + tuck) * sinR;
    final ty = anchorY + (ph / 2) * cosR - tuck * cosR;
    final isLive = livePhotoIndices.contains(0);
    addStep((canvas) async {
      canvas.save();
      canvas.translate(tx, ty);
      canvas.rotate(rot);
      _paintPolaroidBackAndPhoto(canvas, pw, ph, photos.first, style, true, true, watermark, caption: caption);
      canvas.restore();
    });
    if (isLive) advanceAfterLiveWindow();
    addStep((canvas) async {
      canvas.save();
      canvas.translate(tx, ty);
      canvas.rotate(rot);
      _paintPolaroidForeground(canvas, pw, ph, style, null, null, sticker: sticker, avoidTopSticker: true);
      canvas.restore();
    });
  }
}

void _paintPolaroidBackAndPhoto(
  Canvas canvas,
  double pw,
  double ph,
  ui.Image photo,
  _Style style,
  bool mark,
  bool castShadow,
  String watermark, {
  _ShareCaption? caption,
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
}

void _paintPolaroidForeground(
  Canvas canvas,
  double pw,
  double ph,
  _Style style,
  Color? pin,
  ui.Image? grain, {
  _ShareSticker? sticker,
  bool avoidTopSticker = false,
  bool applyGrain = true,
}) {
  final pad = pw * style.pad;
  final bottom = ph * style.foot;
  final frame = Rect.fromCenter(center: Offset.zero, width: pw, height: ph);
  final window = Rect.fromLTWH(
    frame.left + pad,
    frame.top + pad,
    frame.width - pad * 2,
    frame.height - pad - bottom,
  );
  if (applyGrain && style.grain > 0) {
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

void _paintFilmCenterBase(Canvas canvas, double cw, double ch, double stripW) {
  final stripX = (cw - stripW) / 2;
  final bleed = ch * 0.14;
  final pivot = Offset(stripX + stripW / 2, ch / 2);
  canvas.save();
  canvas.clipRect(Rect.fromLTWH(0, 0, cw, ch));
  canvas.translate(pivot.dx, pivot.dy);
  canvas.rotate(0.055);
  canvas.translate(-pivot.dx, -pivot.dy);
  canvas.drawRect(
    Rect.fromLTWH(stripX, 12, stripW, ch),
    Paint()
      ..color = const Color(0x47282012)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 36),
  );
  canvas.drawRect(Rect.fromLTWH(stripX, -bleed, stripW, ch + bleed * 2), Paint()..color = _filmBase);
  final holeW = stripW * 0.052;
  final holeH = stripW * 0.074;
  final holePitch = stripW * 0.136;
  final holeInset = stripW * 0.04;
  final holePaint = Paint()..color = _filmPaper;
  for (final side in [0, 1]) {
    final hx = side == 0 ? stripX + holeInset : stripX + stripW - holeInset - holeW;
    for (var hy = -bleed; hy < ch + bleed; hy += holePitch) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(hx, hy, holeW, holeH), Radius.circular(holeW * 0.2)),
        holePaint,
      );
    }
  }
  canvas.restore();
}

void _paintFilmCenterGatePhoto(
  Canvas canvas,
  double cw,
  double ch,
  double stripW,
  int gateIndex,
  ui.Image photo,
  _Style style,
  ui.Image grain,
) {
  final stripX = (cw - stripW) / 2;
  final rebate = stripW * 0.15;
  final frameW = stripW - rebate * 2;
  final frameH = frameW * 1.5;
  final gap = frameH * 0.095;
  final pitch = frameH + gap;
  final total = frameH * 3 + gap * 2;
  final top = (ch - total) / 2;
  final pivot = Offset(stripX + stripW / 2, ch / 2);
  canvas.save();
  canvas.clipRect(Rect.fromLTWH(0, 0, cw, ch));
  canvas.translate(pivot.dx, pivot.dy);
  canvas.rotate(0.055);
  canvas.translate(-pivot.dx, -pivot.dy);
  final rect = Rect.fromLTWH(stripX + rebate, top + gateIndex * pitch, frameW, frameH);
  _filmPhoto(canvas, photo, rect, style.saturate, grain, style.grain, 0.5, 0.5);
  canvas.restore();
}

void _paintFilmCenterOverlay(
  Canvas canvas,
  double cw,
  double ch,
  double stripW,
  int count,
  String watermark,
) {
  final stripX = (cw - stripW) / 2;
  final rebate = stripW * 0.15;
  final frameW = stripW - rebate * 2;
  final frameH = frameW * 1.5;
  final gap = frameH * 0.095;
  final pitch = frameH + gap;
  final total = frameH * 3 + gap * 2;
  final top = (ch - total) / 2;
  final pivot = Offset(stripX + stripW / 2, ch / 2);
  canvas.save();
  canvas.clipRect(Rect.fromLTWH(0, 0, cw, ch));
  canvas.translate(pivot.dx, pivot.dy);
  canvas.rotate(0.055);
  canvas.translate(-pivot.dx, -pivot.dy);
  final edge = Paint()
    ..color = const Color(0x24F4F0E6)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  const midLabels = ['18', '18A', '19'];
  for (var i = 0; i < 3; i++) {
    final y = top + i * pitch;
    final rect = Rect.fromLTWH(stripX + rebate, y, frameW, frameH);
    canvas.drawRect(rect.deflate(1.0), edge);
    final ny = y + frameH * 0.5;
    final nx = stripX + rebate * 0.5;
    final painter = TextPainter(
      text: TextSpan(
        text: midLabels[i],
        style: TextStyle(color: const Color(0xC8E6D3B0), fontSize: math.max(22, stripW * 0.045), fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
    );
    painter.layout();
    canvas.save();
    canvas.translate(nx, ny);
    canvas.rotate(-math.pi / 2);
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
  }
  if (count > 0) {
    final painter = TextPainter(
      text: TextSpan(
        text: watermark,
        style: TextStyle(color: const Color(0xE6E6D3B0), fontSize: math.max(26, gap * 0.42), fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
    );
    painter.layout();
    painter.paint(canvas, Offset(stripX + stripW / 2 - painter.width / 2, top + frameH + gap / 2 - painter.height / 2));
  }
  canvas.restore();
}
