import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';
import '../models/media_asset.dart';
import '../share/share_card.dart';
import '../theme/app_theme.dart';
import 'preview/image_preview_stage.dart';
import 'preview/preview_gesture_controller.dart';
import 'preview/seamless_preview_image.dart';
import 'share_settings_menu.dart';

class ShareSheet extends StatefulWidget {
  final List<MediaAsset> items;
  final Future<String?> Function(MediaAsset asset) resolveOriginal;
  final void Function(List<MediaAsset> assets) onNeedThumbs;
  final VoidCallback onClose;
  final Offset? originGlobal;

  const ShareSheet({
    super.key,
    required this.items,
    required this.resolveOriginal,
    required this.onNeedThumbs,
    required this.onClose,
    this.originGlobal,
  });

  @override
  State<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<ShareSheet> with TickerProviderStateMixin {
  final List<String> _picked = [];
  final GlobalKey _exportKey = GlobalKey();
  final GlobalKey _stageKey = GlobalKey();
  final Map<String, ({int gen, Uint8List bytes})> _thumbCards = {};
  final Map<String, ({int gen, Uint8List bytes})> _previewCards = {};
  final Map<String, ({int gen, Uint8List bytes})> _exportCards = {};
  final Set<String> _thumbInFlight = {};
  final Set<String> _previewInFlight = {};
  int _style = 0;
  ShareCaptionFont _captionFont = ShareCaptionFont.standard;
  String? _captionLanguage;
  ShareDateFormat _dateFormat = const ShareDateFormat();
  bool _showCity = true;
  bool _showHolidayStickers = true;
  int _stickerRoll = 0;
  final math.Random _stickerRandom = math.Random();
  int _contentGen = 0;
  int _previewTicket = 0;
  String _note = '';
  double _strip = 0;
  double _thumbStride = 66;
  double _maxStrip = 0;
  int _snapGen = 0;
  bool _exporting = false;
  bool _closing = false;
  final Set<String> _thumbAsked = {};
  late final AnimationController _spread;
  late final PreviewGestureController _preview;

  List<MediaAsset> get _images => widget.items.where((item) => item.kind == MediaKind.image).toList();

  @override
  void initState() {
    super.initState();
    _spread = AnimationController(vsync: this, duration: const Duration(milliseconds: 560))
      ..addListener(() {
        if (mounted) setState(() {});
      });
    _preview = PreviewGestureController(vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _spread.value = 1;
      } else {
        _spread.animateTo(1, curve: Curves.easeOutCubic);
      }
      _invalidateAndRebuild();
    });
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    _spread.dispose();
    _preview.dispose();
    super.dispose();
  }

  bool get _isMobile =>
      defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;

  bool get _isMacOS => defaultTargetPlatform == TargetPlatform.macOS;

  bool _handleKeyEvent(KeyEvent event) {
    if (_isMobile) return false;
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
      _requestClose();
      return true;
    }
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
        _preview.cancelHorizontalSwipe();
        _stepStyle(-1);
        return true;
      }
      if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
        _preview.cancelHorizontalSwipe();
        _stepStyle(1);
        return true;
      }
    }
    return false;
  }

  @override
  void didUpdateWidget(ShareSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_picked.isEmpty) return;
    var changed = false;
    for (final id in _picked) {
      final before = _lookup(oldWidget.items, id);
      final after = _lookup(widget.items, id);
      if (before?.thumbnailPath != after?.thumbnailPath || before?.hasThumbnail != after?.hasThumbnail) {
        changed = true;
        break;
      }
    }
    if (changed) _invalidateAndRebuild();
  }

  MediaAsset? _lookup(List<MediaAsset> items, String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  void _askThumb(MediaAsset asset) {
    if (asset.hasThumbnail || _thumbAsked.contains(asset.id)) return;
    _thumbAsked.add(asset.id);
    widget.onNeedThumbs([asset]);
  }

  Future<Uint8List?> _thumbBytes(MediaAsset asset) async {
    final memory = asset.thumbnailBytes;
    if (memory != null && memory.isNotEmpty) return memory;
    final thumb = asset.thumbnailPath;
    if (thumb != null && thumb.isNotEmpty && await File(thumb).exists()) {
      return File(thumb).readAsBytes();
    }
    _askThumb(asset);
    try {
      final path = await widget.resolveOriginal(asset);
      if (path != null && path.isNotEmpty && await File(path).exists()) {
        return await File(path).readAsBytes();
      }
    } catch (_) {}
    return null;
  }

  Future<Uint8List?> _originalBytes(MediaAsset asset) async {
    try {
      final path = await widget.resolveOriginal(asset);
      if (path != null && path.isNotEmpty && await File(path).exists()) {
        return await File(path).readAsBytes();
      }
    } catch (_) {}
    final thumb = asset.thumbnailPath;
    if (thumb != null && thumb.isNotEmpty && await File(thumb).exists()) {
      return File(thumb).readAsBytes();
    }
    final memory = asset.thumbnailBytes;
    if (memory != null && memory.isNotEmpty) return memory;
    _askThumb(asset);
    return null;
  }

  String get _effectiveCaptionLanguage =>
      _captionLanguage ?? (Localizations.maybeLocaleOf(context)?.languageCode == 'en' ? 'en' : 'zh');

  Future<_ShareRenderPayload> _collectPayload({required bool useThumbnails}) async {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
    final watermark = l10n?.shareWatermark ?? 'LightTable';
    final languageCode = _effectiveCaptionLanguage;
    final photos = <Uint8List>[];
    final photoDates = <DateTime?>[];
    final photoLocations = <String?>[];
    final photoSeeds = <String>[];
    final pickedSnapshot = List<String>.from(_picked);
    final imagesSnapshot = _images;
    for (final id in pickedSnapshot) {
      MediaAsset? asset;
      for (final item in imagesSnapshot) {
        if (item.id == id) asset = item;
      }
      if (asset == null) continue;
      final bytes = useThumbnails ? await _thumbBytes(asset) : await _originalBytes(asset);
      if (bytes != null && bytes.isNotEmpty) {
        photos.add(bytes);
        photoDates.add(asset.createdAt);
        final city = _showCity ? asset.gps?.cityName : null;
        photoLocations.add(city == null || city.isEmpty ? null : localizeCityName(city, languageCode));
        photoSeeds.add(_stickerRoll == 0 ? '${asset.id}-share' : '${asset.id}-share-$_stickerRoll');
      }
    }
    return _ShareRenderPayload(
      photos: photos,
      dates: photoDates,
      locations: photoLocations,
      seeds: photoSeeds,
      watermark: watermark,
      languageCode: languageCode,
      captionFont: _captionFont,
      dateFormat: _dateFormat,
      showHolidayStickers: _showHolidayStickers,
    );
  }

  void _invalidateAndRebuild() {
    _contentGen++;
    _ensureStyleCards();
  }

  Future<void> _renderThumbnailForStyle(
    String styleId,
    int gen,
    _ShareRenderPayload payload,
  ) async {
    final flightKey = '$gen:$styleId';
    if (_thumbCards[styleId]?.gen == gen || _thumbInFlight.contains(flightKey)) return;
    _thumbInFlight.add(flightKey);
    try {
      final thumb = await composeShareCardThumbnail(
        payload.photos,
        styleId: styleId,
        watermark: payload.watermark,
        photoDates: payload.dates,
        photoLocations: payload.locations,
        photoSeeds: payload.seeds,
        languageCode: payload.languageCode,
        captionFont: payload.captionFont,
        dateFormat: payload.dateFormat,
        showHolidayStickers: payload.showHolidayStickers,
      );
      if (!mounted || gen != _contentGen) return;
      setState(() {
        _thumbCards[styleId] = (gen: gen, bytes: thumb);
        if (_previewCards[styleId]?.gen != gen) {
          _previewCards.remove(styleId);
        }
      });
    } catch (_) {
      if (!mounted || gen != _contentGen) return;
      if (styleId == shareStyles[_style].id && _previewCards[styleId] == null) {
        setState(() => _note = AppLocalizations.of(context).shareCardError);
      }
    } finally {
      _thumbInFlight.remove(flightKey);
    }
  }

  Future<Uint8List?> _renderPreviewForStyle(String styleId, int gen) async {
    final existing = _previewCards[styleId];
    if (existing != null && existing.gen == gen) return existing.bytes;
    final flightKey = '$gen:$styleId';
    if (_previewInFlight.contains(flightKey)) return null;
    _previewInFlight.add(flightKey);
    try {
      final payload = await _collectPayload(useThumbnails: false);
      if (!mounted || gen != _contentGen) return null;
      final preview = await composeShareCardPreview(
        payload.photos,
        styleId: styleId,
        watermark: payload.watermark,
        photoDates: payload.dates,
        photoLocations: payload.locations,
        photoSeeds: payload.seeds,
        languageCode: payload.languageCode,
        captionFont: payload.captionFont,
        dateFormat: payload.dateFormat,
        showHolidayStickers: payload.showHolidayStickers,
      );
      if (!mounted || gen != _contentGen) return null;
      setState(() => _previewCards[styleId] = (gen: gen, bytes: preview));
      return preview;
    } catch (_) {
      if (!mounted || gen != _contentGen) return null;
      if (styleId == shareStyles[_style].id) {
        setState(() => _note = AppLocalizations.of(context).shareCardError);
      }
      return null;
    } finally {
      _previewInFlight.remove(flightKey);
    }
  }

  Future<void> _ensureStyleCards() async {
    final gen = _contentGen;
    final previewTicket = ++_previewTicket;
    final activeIndex = _style;
    final activeId = shareStyles[activeIndex].id;
    final neighborIndices = <int>[
      if (activeIndex + 1 < shareStyles.length) activeIndex + 1,
      if (activeIndex - 1 >= 0) activeIndex - 1,
    ];
    final needAnyThumb = _thumbCards[activeId]?.gen != gen ||
        neighborIndices.any((idx) => _thumbCards[shareStyles[idx].id]?.gen != gen);
    if (needAnyThumb) {
      final thumbPayload = await _collectPayload(useThumbnails: true);
      if (!mounted || gen != _contentGen) return;
      await _renderThumbnailForStyle(activeId, gen, thumbPayload);
      if (!mounted || gen != _contentGen) return;
      for (final idx in neighborIndices) {
        await _renderThumbnailForStyle(shareStyles[idx].id, gen, thumbPayload);
        if (!mounted || gen != _contentGen) return;
      }
    }
    if (!mounted || gen != _contentGen || previewTicket != _previewTicket) return;
    await _renderPreviewForStyle(activeId, gen);
  }

  void _toggle(MediaAsset asset) {
    setState(() {
      if (_picked.contains(asset.id)) {
        _picked.remove(asset.id);
        _note = '';
      } else if (_picked.length >= 3) {
        _note = AppLocalizations.of(context).shareMaxThree;
        return;
      } else {
        _picked.add(asset.id);
        _note = '';
      }
    });
    _invalidateAndRebuild();
  }

  void _stepStyle(int step) {
    final next = (_style + step).clamp(0, shareStyles.length - 1);
    if (next == _style) return;
    _preview.resetAll();
    setState(() => _style = next);
    _ensureStyleCards();
  }

  void _setCaptionFont(ShareCaptionFont font) {
    if (_captionFont == font) return;
    setState(() => _captionFont = font);
    _invalidateAndRebuild();
  }

  void _setCaptionLanguage(String languageCode) {
    if (_effectiveCaptionLanguage == languageCode) return;
    setState(() => _captionLanguage = languageCode);
    _invalidateAndRebuild();
  }

  void _setDateFormat(ShareDateFormat format) {
    if (_dateFormat == format) return;
    setState(() => _dateFormat = format);
    _invalidateAndRebuild();
  }

  void _setShowCity(bool value) {
    if (_showCity == value) return;
    setState(() => _showCity = value);
    _invalidateAndRebuild();
  }

  void _setShowHolidayStickers(bool value) {
    if (_showHolidayStickers == value) return;
    setState(() {
      _showHolidayStickers = value;
      if (value) {
        var next = _stickerRandom.nextInt(1 << 30) + 1;
        if (next == _stickerRoll) next++;
        _stickerRoll = next;
      }
    });
    _invalidateAndRebuild();
  }

  Widget _settingsMenu(BuildContext context) {
    return ShareSettingsMenu(
      captionFont: _captionFont,
      captionLanguage: _effectiveCaptionLanguage,
      dateFormat: _dateFormat,
      showCity: _showCity,
      showHolidayStickers: _showHolidayStickers,
      onCaptionFontChanged: _setCaptionFont,
      onCaptionLanguageChanged: _setCaptionLanguage,
      onDateFormatChanged: _setDateFormat,
      onShowCityChanged: _setShowCity,
      onShowHolidayStickersChanged: _setShowHolidayStickers,
    );
  }

  Future<void> _requestClose() async {
    if (_closing) return;
    _preview.clearActiveGestures();
    setState(() => _closing = true);
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (!reduce && _spread.value > 0.02) {
      await _spread.animateBack(0, duration: const Duration(milliseconds: 420), curve: Curves.easeIn);
    }
    if (mounted) widget.onClose();
  }

  Future<void> _export() async {
    if (_exporting) return;
    final styleId = shareStyles[_style].id;
    final gen = _contentGen;
    setState(() => _exporting = true);
    try {
      final cached = _exportCards[styleId];
      var bytes = cached != null && cached.gen == gen ? cached.bytes : null;
      if (bytes == null || bytes.isEmpty) {
        final payload = await _collectPayload(useThumbnails: false);
        if (!mounted) return;
        bytes = await composeShareCard(
          payload.photos,
          styleId: styleId,
          watermark: payload.watermark,
          photoDates: payload.dates,
          photoLocations: payload.locations,
          photoSeeds: payload.seeds,
          languageCode: payload.languageCode,
          captionFont: payload.captionFont,
          dateFormat: payload.dateFormat,
          showHolidayStickers: payload.showHolidayStickers,
        );
        if (!mounted) return;
        if (gen == _contentGen) {
          _exportCards[styleId] = (gen: gen, bytes: bytes);
        }
      }
      if (bytes.isEmpty) return;
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, 'lighttable-share.jpg'));
      await file.writeAsBytes(bytes, flush: true);
      if (!mounted) return;
      final node = _exportKey.currentContext?.findRenderObject();
      final box = node is RenderBox && node.hasSize ? node : null;
      final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
      final l10n = AppLocalizations.of(context);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/jpeg', name: l10n.shareFileName)],
        subject: l10n.appTitle,
        sharePositionOrigin: origin,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _note = AppLocalizations.of(context).shareSystemFailed);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Offset _localOrigin(Size size) {
    final global = widget.originGlobal;
    final box = context.findRenderObject() as RenderBox?;
    if (global == null || box == null || !box.hasSize) {
      return Offset(size.width / 2, size.height / 2);
    }
    return box.globalToLocal(global);
  }

  Rect? _stageOriginRect(Size sheetSize) {
    if (!_closing) return null;
    final origin = _localOrigin(sheetSize);
    final sheetBox = context.findRenderObject() as RenderBox?;
    final stageBox = _stageKey.currentContext?.findRenderObject() as RenderBox?;
    final Offset stageOrigin;
    if (sheetBox != null && sheetBox.hasSize && stageBox != null && stageBox.hasSize) {
      stageOrigin = stageBox.globalToLocal(sheetBox.localToGlobal(origin));
    } else {
      stageOrigin = origin;
    }
    return Rect.fromCenter(center: stageOrigin, width: 24, height: 24);
  }

  @override
  Widget build(BuildContext context) {
    final style = shareStyles[_style];
    final images = _images;
    final t = _spread.value.clamp(0.0, 1.0);
    final chrome = ((t - 0.08) / 0.45).clamp(0.0, 1.0);
    final previewOpacity = _closing ? t : chrome;
    return Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          final origin = _localOrigin(size);
          final padding = MediaQuery.paddingOf(context);
          const thumbW = 58.0;
          const thumbH = 76.0;
          const stride = 66.0;
          final maxStrip = (24 + images.length * stride - 8 - size.width).clamp(0.0, 100000.0);
          _thumbStride = stride;
          _maxStrip = maxStrip;
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  child: ListenableBuilder(
                    listenable: _preview,
                    builder: (context, child) => Opacity(
                      opacity: (t * _preview.dismissFade).clamp(0.0, 1.0).toDouble(),
                      child: child,
                    ),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: const ColoredBox(color: Color(0x8C1A1612)),
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: _closing || chrome < 0.4,
                  child: SafeArea(
                    left: false,
                    right: false,
                    child: Column(
                      children: [
                        Opacity(
                          opacity: chrome,
                          child: Padding(
                            padding: EdgeInsets.only(left: padding.left, right: padding.right),
                            child: Row(
                              children: [
                                TextButton(
                                  onPressed: _requestClose,
                                  child: Text(AppLocalizations.of(context).back, style: const TextStyle(color: DeskColors.paper)),
                                ),
                                Expanded(
                                  child: Text(
                                    '${style.localizedLabel(AppLocalizations.of(context))} · ${_style + 1}/${shareStyles.length}',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: DeskColors.muted, fontSize: 13),
                                  ),
                                ),
                                _settingsMenu(context),
                                TextButton(
                                  key: _exportKey,
                                  onPressed: _export,
                                  child: Text(_exporting ? '…' : AppLocalizations.of(context).export, style: const TextStyle(color: DeskColors.amber)),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          child: Opacity(
                            opacity: previewOpacity,
                            child: ImagePreviewStage(
                              key: _stageKey,
                              controller: _preview,
                              itemCount: shareStyles.length,
                              currentIndex: _style,
                              onStep: _stepStyle,
                              itemSizeBuilder: (viewport, index) =>
                                  fitPreviewAspect(viewport, shareStyles[index].aspectRatio),
                              transitionProgress: _closing ? t : 1.0,
                              originRect: _stageOriginRect(size),
                              enabled: !_closing,
                              enableHorizontalSwipe: true,
                              enableDismissSwipe: _isMobile,
                              enableTrackpadDismiss: _isMacOS,
                              enableRightDragPan: !_isMobile,
                              clipBehavior: _closing ? Clip.none : Clip.hardEdge,
                              onDismiss: _requestClose,
                              itemBuilder: (context, index, {required isCurrent}) =>
                                  _previewCard(index, isCurrent: isCurrent),
                            ),
                          ),
                        ),
                        Opacity(
                          opacity: chrome,
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(16 + padding.left, 0, 16 + padding.right, 6),
                            child: Text(
                              _note.isEmpty ? AppLocalizations.of(context).shareHint : _note,
                              textAlign: TextAlign.center,
                              style: TextStyle(color: _note.isEmpty ? DeskColors.muted : const Color(0xFFE07A62), fontSize: 12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 96),
                      ],
                    ),
                  ),
                ),
              ),
              for (var index = 0; index < images.length; index++)
                _flyingThumb(
                  asset: images[index],
                  index: index,
                  count: images.length,
                  origin: origin,
                  t: t,
                  size: size,
                  padding: padding,
                  thumbW: thumbW,
                  thumbH: thumbH,
                  stride: stride,
                  maxStrip: maxStrip,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _previewCard(int index, {required bool isCurrent}) {
    final styleId = shareStyles[index].id;
    final thumb = _thumbCards[styleId]?.bytes;
    final preview = _previewCards[styleId]?.bytes;
    final placeholder = Center(
      child: Text(AppLocalizations.of(context).shareComposing, style: const TextStyle(color: DeskColors.muted)),
    );
    if (!isCurrent) {
      final neighbor = thumb ?? preview;
      return SeamlessPreviewImage(
        itemKey: 'share-neighbor-$styleId',
        baseImage: neighbor != null && neighbor.isNotEmpty ? MemoryImage(neighbor) : null,
        baseImageKey: ValueKey('share-neighbor-$styleId'),
        placeholder: placeholder,
      );
    }
    return SeamlessPreviewImage(
      itemKey: styleId,
      baseImage: thumb != null && thumb.isNotEmpty ? MemoryImage(thumb) : null,
      baseImageKey: ValueKey('share-thumb-$styleId'),
      highResImage: preview != null && preview.isNotEmpty ? MemoryImage(preview) : null,
      highResImageKey: ValueKey('share-preview-$styleId'),
      placeholder: placeholder,
    );
  }

  Widget _flyingThumb({
    required MediaAsset asset,
    required int index,
    required int count,
    required Offset origin,
    required double t,
    required Size size,
    required EdgeInsets padding,
    required double thumbW,
    required double thumbH,
    required double stride,
    required double maxStrip,
  }) {
    final depth = math.min(3, math.max(0, count - 1 - index));
    final fan = Offset(depth == 0 ? 0 : -depth * 7.0, depth * 5.0);
    final target = Offset(
      padding.left + 12 + index * stride + thumbW / 2 - _strip,
      size.height - padding.bottom - 12 - thumbH / 2,
    );
    final center = Offset.lerp(origin + fan, target, t)!;
    final w = 142 + (thumbW - 142) * t;
    final h = 172 + (thumbH - 172) * t;
    final fade = ((t - 0.02) / 0.35).clamp(0.0, 1.0);
    final order = _picked.indexOf(asset.id);
    final on = order >= 0;
    return Positioned(
      left: center.dx - w / 2,
      top: center.dy - h / 2,
      width: w,
      height: h,
      child: IgnorePointer(
        ignoring: t < 0.98,
        child: Opacity(
          opacity: fade,
          child: GestureDetector(
            onTap: () => _toggle(asset),
            onHorizontalDragDown: (_) => _snapGen += 1,
            onHorizontalDragUpdate: (event) {
              setState(() => _strip = (_strip - event.delta.dx).clamp(0.0, maxStrip));
            },
            onHorizontalDragEnd: (_) => _snapStrip(),
            onHorizontalDragCancel: _snapStrip,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFFB59262),
                border: Border.all(color: on ? DeskColors.amber : Colors.transparent, width: 2),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(3, 3, 3, 4 + 4 * t),
                child: Stack(
                  children: [
                    Positioned.fill(child: _LazyThumb(asset: asset, onNeed: _askThumb)),
                    if (on)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          width: 16,
                          height: 16,
                          alignment: Alignment.center,
                          color: DeskColors.amber,
                          child: Text(
                            '${order + 1}',
                            style: const TextStyle(color: DeskColors.ink, fontSize: 10, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _snapStrip() {
    final target = _nearestPhotoEdge(_strip, _thumbStride, _maxStrip);
    if ((target - _strip).abs() < 0.5) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _strip = target);
      return;
    }
    final from = _strip;
    final gen = ++_snapGen;
    final start = DateTime.now();
    void tick() {
      if (!mounted || gen != _snapGen) return;
      final raw = (DateTime.now().difference(start).inMilliseconds / 180).clamp(0.0, 1.0);
      final eased = 1 - math.pow(1 - raw, 3).toDouble();
      setState(() => _strip = from + (target - from) * eased);
      if (raw < 1) Timer(const Duration(milliseconds: 16), tick);
    }
    tick();
  }

  double _nearestPhotoEdge(double offset, double stride, double max) {
    if (stride <= 1 || max <= 0) return 0;
    final snapped = (offset / stride).round() * stride;
    final clamped = snapped.clamp(0.0, max);
    return (max - offset).abs() <= (clamped - offset).abs() ? max : clamped;
  }
}

class _LazyThumb extends StatefulWidget {
  final MediaAsset asset;
  final void Function(MediaAsset asset) onNeed;

  const _LazyThumb({required this.asset, required this.onNeed});

  @override
  State<_LazyThumb> createState() => _LazyThumbState();
}

class _LazyThumbState extends State<_LazyThumb> {
  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(_LazyThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset.id != widget.asset.id) _ask();
  }

  void _ask() {
    if (widget.asset.hasThumbnail) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.asset.hasThumbnail) return;
      widget.onNeed(widget.asset);
    });
  }

  @override
  Widget build(BuildContext context) {
    final asset = widget.asset;
    final bytes = asset.thumbnailBytes;
    if (bytes != null && bytes.isNotEmpty) {
      return Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
    }
    final path = asset.thumbnailPath;
    if (path != null && path.isNotEmpty) {
      return Image.file(
        File(path),
        fit: BoxFit.cover,
        cacheWidth: 160,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) {
          widget.onNeed(asset);
          return const _ThumbWait();
        },
      );
    }
    return const _ThumbWait();
  }
}

class _ThumbWait extends StatelessWidget {
  const _ThumbWait();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8A7156), Color(0xFF4E4034)],
        ),
      ),
    );
  }
}

class _ShareRenderPayload {
  final List<Uint8List> photos;
  final List<DateTime?> dates;
  final List<String?> locations;
  final List<String> seeds;
  final String watermark;
  final String languageCode;
  final ShareCaptionFont captionFont;
  final ShareDateFormat dateFormat;
  final bool showHolidayStickers;

  const _ShareRenderPayload({
    required this.photos,
    required this.dates,
    required this.locations,
    required this.seeds,
    required this.watermark,
    required this.languageCode,
    required this.captionFont,
    required this.dateFormat,
    required this.showHolidayStickers,
  });
}
