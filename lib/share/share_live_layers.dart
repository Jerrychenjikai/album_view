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
class ShareCardLayers {
  final Uint8List basePng;
  final List<ShareLiveLayer> liveLayers;

  const ShareCardLayers({required this.basePng, required this.liveLayers});
}

/// Single unified, data-driven rendering pipeline for ALL share templates.
///
/// Consumes only [spec] (`ShareTemplateSpec`) plus user settings & photos to
/// produce either:
/// - a single flat [ui.Image] (when [livePhotoIndices] is empty), or
/// - layered `basePng` + per-live-slot transparent `overlayPng`s (when
///   [livePhotoIndices] is non-empty).
Future<({List<ui.Image> stageImages, List<SharePhotoSlot> liveSlots})> _renderShareTemplateStages(
  List<Uint8List> photos, {
  required ShareTemplateSpec spec,
  required Set<int> livePhotoIndices,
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

  ui.Image? backImage;
  var disposeBackImage = false;
  var backAlreadyBlurred = false;
  late final double cw;
  late final double ch;
  final tier = maxDimension != null && maxDimension <= shareThumbnailMaxDimension
      ? 'thumb'
      : (maxDimension != null && maxDimension <= sharePreviewMaxDimension ? 'preview' : 'full');
  final tierMaxDim = switch (tier) {
    'thumb' => shareThumbnailMaxDimension,
    'preview' => sharePreviewMaxDimension,
    _ => shareExportMaxDimension,
  };
  final hasBlur = spec.blurStrength > 0.001;
  if (spec.backgroundBytes != null && spec.backgroundBytes!.isNotEmpty) {
    final rawBg = await _decode(spec.backgroundBytes!);
    if (rawBg != null) {
      if (hasBlur) {
        backImage = await _renderCustomBgVariant(
          rawBg,
          targetMaxDim: tierMaxDim,
          blurStrength: spec.blurStrength,
        );
        rawBg.dispose();
        backAlreadyBlurred = true;
      } else {
        backImage = rawBg;
      }
      disposeBackImage = true;
    }
    cw = spec.canvasWidth > 0 ? spec.canvasWidth : (backImage?.width.toDouble() ?? 3456.0);
    ch = spec.canvasHeight > 0 ? spec.canvasHeight : (backImage?.height.toDouble() ?? 2304.0);
  } else if (spec.backgroundFilePath != null && spec.backgroundFilePath!.isNotEmpty) {
    if (hasBlur && spec.bypassBlurCache) {
      // Live slider scrubbing: blur directly from the sharp tier image at this tier's resolution.
      final sharpPath = customBackgroundTierPath(
        spec.backgroundFilePath!,
        tier: tier,
        blurred: false,
      );
      ui.Image? sharpImg = _customBgMemoryCache[sharpPath];
      var disposeSharp = false;
      if (sharpImg == null) {
        final sharpFile = File(sharpPath);
        final sourceFile = await sharpFile.exists() ? sharpFile : File(spec.backgroundFilePath!);
        if (await sourceFile.exists()) {
          sharpImg = await _decode(await sourceFile.readAsBytes());
          if (sharpImg != null && sourceFile.path == sharpPath) {
            _customBgMemoryCache[sharpPath] = sharpImg;
          } else {
            disposeSharp = sharpImg != null;
          }
        }
      }
      if (sharpImg != null) {
        backImage = await _renderCustomBgVariant(
          sharpImg,
          targetMaxDim: tierMaxDim,
          blurStrength: spec.blurStrength,
        );
        if (disposeSharp) sharpImg.dispose();
        disposeBackImage = true;
        backAlreadyBlurred = true;
      }
    } else {
      final tierPath = customBackgroundTierPath(
        spec.backgroundFilePath!,
        tier: tier,
        blurred: hasBlur,
      );
      final cached = _customBgMemoryCache[tierPath];
      if (cached != null) {
        backImage = cached;
        backAlreadyBlurred = hasBlur;
      } else if (await File(tierPath).exists()) {
        final loaded = await _decode(await File(tierPath).readAsBytes());
        if (loaded != null) {
          _customBgMemoryCache[tierPath] = loaded;
          backImage = loaded;
          backAlreadyBlurred = hasBlur;
        }
      } else {
        final fallbackFile = File(spec.backgroundFilePath!);
        if (await fallbackFile.exists()) {
          final rawBg = await _decode(await fallbackFile.readAsBytes());
          if (rawBg != null) {
            final rendered = await _renderCustomBgVariant(
              rawBg,
              targetMaxDim: tierMaxDim,
              blurStrength: hasBlur ? spec.blurStrength : 0.0,
            );
            rawBg.dispose();
            _customBgMemoryCache[tierPath] = rendered;
            backImage = rendered;
            backAlreadyBlurred = hasBlur;
            final jpg = await _encodeUiImageJpg(rendered);
            if (jpg.isNotEmpty) {
              try {
                await File(tierPath).writeAsBytes(jpg, flush: true);
              } catch (_) {}
            }
          }
        }
      }
    }
    cw = spec.canvasWidth > 0 ? spec.canvasWidth : (backImage?.width.toDouble() ?? 3456.0);
    ch = spec.canvasHeight > 0 ? spec.canvasHeight : (backImage?.height.toDouble() ?? 2304.0);
  } else if (spec.backgroundAsset != null && spec.backgroundAsset!.isNotEmpty) {
    backImage = await _background(spec.backgroundAsset!);
    cw = backImage.width.toDouble();
    ch = backImage.height.toDouble();
  } else {
    cw = spec.canvasWidth;
    ch = spec.canvasHeight;
  }

  final maxSide = math.max(cw, ch);
  final scale = (maxDimension != null && maxDimension > 0 && maxSide > maxDimension)
      ? maxDimension / maxSide
      : 1.0;
  final outW = math.max(1, (cw * scale).round());
  final outH = math.max(1, (ch * scale).round());

  final templateSlots = decoded.isEmpty || decoded.length > spec.layouts.length
      ? const <ShareTemplateSlot>[]
      : spec.layouts[decoded.length - 1];
  final liveSlots = <SharePhotoSlot>[
    for (var z = 0; z < templateSlots.length; z++)
      if (livePhotoIndices.contains(templateSlots[z].photoIndex))
        SharePhotoSlot.fromTemplateSlot(slot: templateSlots[z], spec: spec, zOrder: z),
  ];

  final stageCount = liveSlots.length + 1;
  final stagePainters = List<List<Future<void> Function(Canvas)>>.generate(stageCount, (_) => []);
  var currentStage = 0;

  void addStep(Future<void> Function(Canvas) step) => stagePainters[currentStage].add(step);
  void advanceAfterLiveWindow() {
    if (currentStage + 1 < stageCount) currentStage++;
  }

  final grain = spec.grain > 0 ? await _grainImage() : null;
  final warmed = <ui.Image>[];

  // 1. Background (asset/file/memory image with optional blur, and/or programmatic painter).
  addStep((canvas) async {
    if (backImage != null) {
      final dst = Rect.fromLTWH(0, 0, cw, ch);
      final src = Rect.fromLTWH(0, 0, backImage.width.toDouble(), backImage.height.toDouble());
      final paint = Paint()..filterQuality = FilterQuality.medium;
      if (hasBlur && !backAlreadyBlurred) {
        final sigma = customBlurSigmaFor(math.max(cw, ch), spec.blurStrength);
        paint.imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.clamp);
        canvas.save();
        canvas.clipRect(dst);
        canvas.drawImageRect(backImage, src, dst, paint);
        canvas.restore();
      } else {
        canvas.drawImageRect(backImage, src, dst, paint);
      }
    }
    if (spec.backgroundPainter != null) {
      await spec.backgroundPainter!(canvas, cw, ch, decoded, spec, watermark, grain);
    }
  });

  // 2. Photo slots in back-to-front zOrder, all stretched via `_drawIntoQuad`.
  final photoMaxW = (1920.0 * scale).clamp(160.0, 1920.0);
  for (final slot in templateSlots) {
    final idx = slot.photoIndex;
    if (idx < 0 || idx >= decoded.length) continue;
    final isLive = livePhotoIndices.contains(idx);
    final opening = [for (final pt in slot.quad) Offset(pt.dx * cw, pt.dy * ch)];
    final sticker = idx < stickers.length ? stickers[idx] : null;
    final caption = idx < captions.length ? captions[idx] : null;

    ui.Image photoSource = decoded[idx];
    if (spec.warm > 0) {
      final graded = await _warmPhoto(photoSource, spec.saturate, spec.warm, maxW: photoMaxW);
      warmed.add(graded);
      photoSource = graded;
    }

    if (spec.hasPolaroidBorder && slot.polaroid != null && spec.polaroidStyle != null) {
      final pStyle = spec.polaroidStyle!;
      final placement = slot.polaroid!;
      final pw = placement.widthFrac * cw;
      final ph = pw * 1.22;
      final pin = pStyle.pins ? _pins[idx % _pins.length] : null;

      addStep((canvas) async {
        canvas.save();
        canvas.translate(placement.centerX * cw, placement.centerY * ch);
        canvas.rotate(placement.rotation);
        _paintPolaroidBack(canvas, pw, ph, pStyle, slot.showWatermark, watermark, caption: caption);
        canvas.restore();
        _drawIntoQuad(
          canvas,
          photoSource,
          opening,
          saturate: spec.warm > 0 ? 1.0 : spec.saturate,
        );
      });
      if (isLive) advanceAfterLiveWindow();
      addStep((canvas) async {
        canvas.save();
        canvas.translate(placement.centerX * cw, placement.centerY * ch);
        canvas.rotate(placement.rotation);
        _paintPolaroidForeground(
          canvas,
          pw,
          ph,
          pStyle,
          spec.grain,
          pin,
          grain,
          sticker: sticker,
          avoidTopSticker: placement.avoidTopSticker,
          applyGrain: !isLive,
        );
        canvas.restore();
      });
    } else {
      addStep((canvas) async {
        spec.slotFramePainter?.call(canvas, cw, ch, slot, spec, watermark);
        _drawIntoQuad(
          canvas,
          photoSource,
          opening,
          saturate: spec.warm > 0 ? 1.0 : spec.saturate,
          multiplyTint: spec.photoMultiplyTint,
          grain: (!isLive && spec.grain > 0) ? grain : null,
          grainAmount: spec.grain,
        );
      });
      if (isLive) advanceAfterLiveWindow();
    }
  }

  // 3. Foreground decorations & non-Polaroid corner holiday stickers.
  addStep((canvas) async {
    spec.foregroundPainter?.call(canvas, cw, ch, decoded.length, spec, watermark);
    if (!spec.hasPolaroidBorder) {
      _paintNonPolaroidCornerStickers(canvas, cw, ch, spec.id, decoded.length, stickers);
    }
  });

  final stageImages = <ui.Image>[];
  for (final steps in stagePainters) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    if (scale < 1.0) canvas.scale(scale, scale);
    for (final step in steps) {
      await step(canvas);
    }
    final picture = recorder.endRecording();
    final imgOut = await picture.toImage(outW, outH);
    picture.dispose();
    stageImages.add(imgOut);
  }

  for (final image in decoded) {
    image.dispose();
  }
  for (final image in warmed) {
    image.dispose();
  }
  if (disposeBackImage) {
    backImage?.dispose();
  }

  return (stageImages: stageImages, liveSlots: liveSlots);
}

/// Renders a share card split into transparent PNG layers around each Live Photo
/// in [livePhotoIndices] so borders, drop shadows, pushpins, holiday stickers,
/// captions, and overlapping upper cards always occlude lower-layer videos.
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
  final spec = shareTemplateSpecById(styleId);
  if (spec == null) throw StateError('还没有这个风格');

  final rendered = await _renderShareTemplateStages(
    photos,
    spec: spec,
    livePhotoIndices: livePhotoIndices,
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

  final pngStages = <Uint8List>[];
  for (final imgOut in rendered.stageImages) {
    final png = await imgOut.toByteData(format: ui.ImageByteFormat.png);
    imgOut.dispose();
    pngStages.add(
      png == null ? Uint8List(0) : png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes),
    );
  }

  final layers = <ShareLiveLayer>[
    for (var i = 0; i < rendered.liveSlots.length; i++)
      ShareLiveLayer(slot: rendered.liveSlots[i], overlayPng: pngStages[i + 1]),
  ];
  return ShareCardLayers(basePng: pngStages.first, liveLayers: layers);
}
