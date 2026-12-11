import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../models/holiday.dart';
import '../models/media_asset.dart';
import '../theme/app_theme.dart';
import '../timeline/time_resolution.dart';
import 'preview/polaroid_card.dart';
import 'preview/slice_bar.dart';
import 'preview/video_scrubber_bar.dart';
import 'preview/video_session.dart';
import 'preview/zoom_gesture_controller.dart';
import 'preview/zoomed_media_view.dart';
import 'video_playback.dart';

/// Blurred light table, with one batch laid out in as many rows as the track.
class BatchPreview extends StatefulWidget {
  final List<MediaAsset> items;
  final int rows;
  final TimeResolution resolution;
  final Offset? originGlobal;
  final Future<String?> Function(MediaAsset asset)? resolveOriginal;
  final Future<void> Function(MediaAsset asset)? onReveal;
  final String locateLabel;
  final VoidCallback onClose;
  final void Function(List<MediaAsset> page)? onFocusPage;
  final VideoPlayback Function()? videoPlaybackFactory;

  const BatchPreview({
    super.key,
    required this.items,
    required this.rows,
    required this.resolution,
    required this.onClose,
    this.originGlobal,
    this.resolveOriginal,
    this.onReveal,
    this.locateLabel = 'Show in Folder',
    this.onFocusPage,
    this.videoPlaybackFactory,
  });

  @override
  State<BatchPreview> createState() => _BatchPreviewState();
}

class _BatchPreviewState extends State<BatchPreview> with TickerProviderStateMixin {
  final Map<String, GlobalKey> _keys = {};
  final Map<String, GlobalKey> _locateKeys = {};
  final Map<int, Offset> _pointers = {};
  final Set<String> _flipped = {};
  final GlobalKey _barKey = GlobalKey();
  final GlobalKey _scrubberKey = GlobalKey();
  final ScrollController _sliceScroll = ScrollController();
  bool _revealedNewestSlice = false;
  int _sliceRevealTries = 0;
  String? _announcedPage;

  double _travel = 0;
  bool _dragged = false;
  bool _held = false;
  String? _zoomId;
  bool _panZoomActive = false;
  Size _view = Size.zero;
  double _offset = 0;
  double? _snapStartOffset;
  Offset? _gridDownPos;
  int _gridAxis = 0;
  double _gridDismissDy = 0;
  double _maxOffset = 0;
  double _stride = 1;
  int _snapGen = 0;
  Timer? _snapWait;
  Timer? _hold;
  String? _holdId;
  String? _sliceId;
  late final AnimationController _spread;
  late final AnimationController _pop;
  late final ZoomGestureController _zoom;
  late final VideoSession _video;
  int _photoTicket = 0;
  bool _closing = false;
  String? _originFor;
  String? _originPath;
  int _originTicket = 0;
  Map<String, Holiday>? _decorations;

  bool get _isMobile =>
      defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;

  bool get _isMacOS => defaultTargetPlatform == TargetPlatform.macOS;

  bool get _isPC => !_isMobile && !_isMacOS;

  bool get _photoReady => _zoomId != null && _pop.value > 0.98 && !_pop.isAnimating;

  Map<String, Holiday> get _decorationsMap =>
      _decorations ??= HolidayRegistry.decoratedAssetsForBatch(widget.items);

  int get _zoomIndex => _zoomId == null ? -1 : widget.items.indexWhere((item) => item.id == _zoomId);

  double get _pageStride => (_view == Size.zero ? 1.0 : _view.width) + 24.0;

  MediaAsset? get _zoomedAsset {
    final idx = _zoomIndex;
    return idx < 0 ? null : widget.items[idx];
  }

  @override
  void didUpdateWidget(BatchPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.items, widget.items)) {
      _decorations = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _spread = AnimationController(vsync: this, duration: const Duration(milliseconds: 560))
      ..addListener(_rebuild);
    _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 340))
      ..addListener(_rebuild);
    _zoom = ZoomGestureController(vsync: this)..addListener(_rebuild);
    _video = VideoSession(
      resolveOriginal: widget.resolveOriginal,
      playbackFactory: widget.videoPlaybackFactory,
    )..addListener(_rebuild);
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _spread.value = 1;
      } else {
        _spread.forward();
      }
      _announcePage(_slices);
      _revealNewestSlice();
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    _hold?.cancel();
    _snapWait?.cancel();
    _video.removeListener(_rebuild);
    _video.dispose();
    _zoom.removeListener(_rebuild);
    _zoom.dispose();
    _sliceScroll.dispose();
    _spread.dispose();
    _pop.dispose();
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  GlobalKey _keyFor(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  GlobalKey _locateKey(String id) => _locateKeys.putIfAbsent(id, GlobalKey.new);

  void _armOriginal(String? id) {
    if (id == null || id == _originFor) return;
    _originFor = id;
    _originPath = null;
    MediaAsset? asset;
    for (final item in widget.items) {
      if (item.id == id) asset = item;
    }
    if (asset == null) return;
    final direct = asset.filePath;
    if (direct.isNotEmpty && File(direct).existsSync()) {
      _originPath = direct;
      return;
    }
    final resolve = widget.resolveOriginal;
    if (resolve == null) return;
    final ticket = ++_originTicket;
    resolve(asset).then((found) {
      if (!mounted || ticket != _originTicket || _zoomId != id) return;
      setState(() => _originPath = found);
    });
  }

  Offset _localOrigin(BoxConstraints constraints) {
    final global = widget.originGlobal;
    final box = context.findRenderObject() as RenderBox?;
    if (global == null || box == null || !box.hasSize) {
      return Offset(constraints.maxWidth / 2, constraints.maxHeight / 2);
    }
    return box.globalToLocal(global);
  }

  Offset _globalToLocal(Offset global) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return global;
    return box.globalToLocal(global);
  }

  List<Offset> _localPointerList() => _pointers.values.map(_globalToLocal).toList();

  List<PreviewSlice> get _slices => previewSlices(widget.items, widget.resolution);

  List<MediaAsset> _pageOf(List<PreviewSlice> slices) {
    if (slices.isEmpty) return widget.items;
    final id = _activeId(slices);
    for (final slice in slices) {
      if (slice.id == id) return slice.items;
    }
    return slices.last.items;
  }

  /// Slices run oldest to newest. A large batch opens on the newest page,
  /// which is also the page whose thumbnails are decoded first.
  String _activeId(List<PreviewSlice> slices) {
    if (slices.isEmpty) return '';
    if (_sliceId != null && slices.any((slice) => slice.id == _sliceId)) return _sliceId!;
    return slices.last.id;
  }

  void _announcePage(List<PreviewSlice> slices) {
    final page = _pageOf(slices);
    final id = slices.isEmpty ? '' : _activeId(slices);
    if (_announcedPage == id) return;
    _announcedPage = id;
    widget.onFocusPage?.call(page);
  }

  void _revealNewestSlice() {
    if (_revealedNewestSlice || !mounted) return;
    if (_sliceRevealTries >= 8) {
      _revealedNewestSlice = true;
      return;
    }
    _sliceRevealTries++;
    if (!_sliceScroll.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealNewestSlice());
      return;
    }
    final position = _sliceScroll.position;
    final target = position.maxScrollExtent;
    if (target > position.pixels + 1) {
      position.jumpTo(target);
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealNewestSlice());
      return;
    }
    _revealedNewestSlice = true;
  }

  void _cancelHold() {
    _hold?.cancel();
    _hold = null;
    _holdId = null;
  }

  void _toggleFlip(String id) {
    setState(() {
      if (_flipped.contains(id)) {
        _flipped.remove(id);
      } else {
        _flipped.add(id);
      }
    });
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (_isMobile) return false;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) {
        if (_zoomId != null) {
          _leavePhoto();
        } else {
          _requestClose();
        }
        return true;
      }
      return false;
    }
    if (_zoomId == null || !_photoReady) return false;
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
        event.logicalKey == LogicalKeyboardKey.arrowRight) {
      if (event is KeyDownEvent || event is KeyRepeatEvent) {
        _stepPhoto(event.logicalKey == LogicalKeyboardKey.arrowRight ? 1 : -1);
        return true;
      }
      return false;
    }
    if (event.logicalKey != LogicalKeyboardKey.space) return false;
    final asset = _zoomedAsset;
    if (asset == null || asset.kind != MediaKind.video) return false;
    if (event is KeyRepeatEvent) return true;
    if (event is KeyDownEvent) {
      _video.togglePlayPause(asset);
      return true;
    }
    return false;
  }

  bool _stepPhoto(int step) {
    final id = _zoomId;
    if (id == null || step == 0) return false;
    final currentIndex = widget.items.indexWhere((item) => item.id == id);
    if (currentIndex < 0) return false;
    final nextIndex = currentIndex + step;
    if (nextIndex < 0 || nextIndex >= widget.items.length) return false;
    final next = widget.items[nextIndex];
    _photoTicket++;
    _video.clear();
    _zoom.resetAll();
    if (next.kind == MediaKind.image) _armOriginal(next.id);
    final slices = _slices;
    var nextSliceId = _sliceId;
    if (slices.length > 1) {
      for (final slice in slices) {
        if (slice.items.any((item) => item.id == next.id)) {
          nextSliceId = slice.id;
          break;
        }
      }
    }
    setState(() {
      _zoomId = next.id;
      _sliceId = nextSliceId;
    });
    _announcePage(slices);
    return true;
  }

  void _openPhoto(String id) {
    _photoTicket++;
    _video.clear();
    MediaAsset? asset;
    for (final item in widget.items) {
      if (item.id == id) asset = item;
    }
    if (asset != null && asset.kind == MediaKind.image) {
      _armOriginal(id);
    }
    _zoom.resetAll();
    setState(() => _zoomId = id);
    if (MediaQuery.disableAnimationsOf(context)) {
      _pop.value = 1;
    } else {
      _pop.forward(from: 0);
    }
  }

  void _leavePhoto() {
    if (_zoomId == null) return;
    final ticket = ++_photoTicket;
    _video.clear();
    _zoom.clearActiveGestures();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pop.value = 0;
      _zoom.resetAll();
      setState(() => _zoomId = null);
      return;
    }
    _pop.reverse().whenComplete(() {
      if (!mounted || ticket != _photoTicket) return;
      _zoom.resetAll();
      setState(() => _zoomId = null);
    });
  }

  String _zoomHint(BuildContext context) => zoomPreviewHint(
        context,
        isVideo: _zoomedAsset?.kind == MediaKind.video,
        isMobile: _isMobile,
        isMacOS: _isMacOS,
      );

  bool _inBar(Offset global) {
    final box = _barKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    final local = box.globalToLocal(global);
    return local.dx >= 0 && local.dy >= 0 && local.dx <= box.size.width && local.dy <= box.size.height;
  }

  bool _inScrubber(Offset global) {
    final box = _scrubberKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    final local = box.globalToLocal(global);
    return local.dx >= 0 && local.dy >= 0 && local.dx <= box.size.width && local.dy <= box.size.height;
  }

  bool _insidePhoto(Offset global) {
    if (_zoomId == null) return false;
    final local = _globalToLocal(global);
    final rect = _photoRect();
    final t = Curves.easeOutCubic.transform(_pop.value.clamp(0.0, 1.0));
    final scale = (1 + (_zoom.scale - 1) * t) * (1 + (_zoom.dismissScale - 1) * t);
    final hit = Rect.fromCenter(center: rect.center, width: rect.width * scale, height: rect.height * scale);
    return hit.contains(local);
  }

  void _requestClose() {
    if (_closing) return;
    _closing = true;
    _cancelHold();
    _video.clear();
    if (MediaQuery.disableAnimationsOf(context) || _spread.value <= 0.02) {
      widget.onClose();
      return;
    }
    _spread.reverse().whenComplete(() {
      if (mounted) widget.onClose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final rows = math.max(1, widget.rows);
    final slices = _slices;
    final page = _pageOf(slices);
    final activeId = _activeId(slices);
    final showBar = slices.length > 1;
    final popping = _zoomId != null && _pop.value > 0.01;
    final dismissFade = _zoom.dismissFade;
    final blur = 8 * Curves.easeOutCubic.transform(_pop.value.clamp(0.0, 1.0)) * dismissFade;
    return LayoutBuilder(
      builder: (context, constraints) {
        final safe = MediaQuery.paddingOf(context);
        final gap = 16.0;
        final bar = showBar ? 52.0 : 0.0;
        final topInset = safe.top + bar;
        final bottomInset = safe.bottom;
        final usableHeight = (constraints.maxHeight - topInset - bottomInset).clamp(1.0, 10000.0).toDouble();
        final cardH = ((usableHeight - 36 - gap * (rows - 1)) / rows).clamp(120.0, 440.0).toDouble();
        final cardW = cardH * 142 / 172;
        _view = Size(constraints.maxWidth, constraints.maxHeight);
        final stride = cardW + 20;
        _stride = stride;
        final columnCount = (page.length / rows).ceil();
        final gridH = rows * cardH + (rows - 1) * gap;
        final startInset = 28.0 + safe.left;
        final endInset = 28.0 + safe.right;
        _maxOffset = math.max(0.0, startInset + endInset - 20 + columnCount * stride - constraints.maxWidth);
        final offset = _offset.clamp(0.0, _maxOffset);
        final t = Curves.easeOutCubic.transform(_spread.value.clamp(0.0, 1.0));
        final origin = _localOrigin(constraints);
        final gridFade = 1 - (_gridDismissDy / 420).clamp(0.0, 0.5).toDouble();
        final veil = (179 * t * gridFade).round().clamp(0, 255);

        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _up,
          onPointerSignal: _signal,
          onPointerPanZoomStart: _panZoomStart,
          onPointerPanZoomUpdate: _panZoomUpdate,
          onPointerPanZoomEnd: _panZoomEnd,
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18 * t, sigmaY: 18 * t),
              child: ColoredBox(
                color: Color.fromARGB(veil, 0x1A, 0x16, 0x12),
                child: Stack(
                  children: [
                    for (var index = 0; index < page.length; index++)
                      if (showGridCard(index, rows, stride, cardW, startInset, offset, constraints.maxWidth, t))
                        buildPlacedPolaroidCard(
                          context: context,
                          index: index,
                          rows: rows,
                          stride: stride,
                          cardW: cardW,
                          cardH: cardH,
                          gap: gap,
                          gridH: gridH,
                          startInset: startInset,
                          offset: offset,
                          topInset: topInset,
                          bottomInset: bottomInset,
                          dismissDy: _gridDismissDy * 0.5,
                          count: page.length,
                          page: page,
                          origin: origin,
                          t: t,
                          constraints: constraints,
                          isZoomed: page[index].id == _zoomId,
                          hasZoom: _zoomId != null,
                          popValue: _pop.value,
                          cardKey: _keyFor(page[index].id),
                          locateKey: _locateKey(page[index].id),
                          flipped: _flipped.contains(page[index].id),
                          locateLabel: widget.locateLabel,
                          holiday: _decorationsMap[page[index].id],
                        ),
                    if (popping)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                            child: ColoredBox(
                              color: Color.fromRGBO(0x1A, 0x16, 0x12, 0.2 * _pop.value.clamp(0.0, 1.0) * dismissFade),
                            ),
                          ),
                        ),
                      ),
                    if (showBar)
                      Positioned(
                        key: _barKey,
                        top: safe.top + 8,
                        left: 0,
                        right: 0,
                        height: 40,
                        child: PreviewSliceBar(
                          slices: slices,
                          activeId: activeId,
                          controller: _sliceScroll,
                          ignoring: _zoomId != null,
                          onSelect: (slice) {
                            _cancelSnap();
                            _snapStartOffset = null;
                            setState(() {
                              _sliceId = slice.id;
                              _offset = 0;
                            });
                            _announcePage(slices);
                          },
                        ),
                      ),
                    if (_zoomId != null) ..._zoomedLayers(),
                    if (_zoomId != null && _zoomedAsset?.kind == MediaKind.video)
                      Positioned(
                        left: 16 + safe.left,
                        right: 16 + safe.right,
                        bottom: 38 + safe.bottom,
                        child: Opacity(
                          opacity: (_pop.value.clamp(0.0, 1.0) * dismissFade).clamp(0.0, 1.0).toDouble(),
                          child: Center(
                            child: ConstrainedBox(
                              key: _scrubberKey,
                              constraints: const BoxConstraints(maxWidth: 520),
                              child: VideoScrubberBar(
                                asset: _zoomedAsset!,
                                playback: _video.playbackFor(_zoomedAsset!.id),
                                onTogglePlay: () {
                                  final asset = _zoomedAsset;
                                  if (asset != null && _photoReady) _video.togglePlayPause(asset);
                                },
                                onSeek: (target) {
                                  final asset = _zoomedAsset;
                                  if (asset != null && _photoReady) _video.seekTo(asset, target);
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: safe.left,
                      right: safe.right,
                      bottom: 14 + safe.bottom,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: t,
                          child: Text(
                            _zoomId == null
                                ? (_isMobile
                                    ? AppLocalizations.of(context).previewHintGridMobile
                                    : AppLocalizations.of(context).previewHintGrid)
                                : _zoomHint(context),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: DeskColors.muted, fontSize: 12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Size _fitPhoto(Size view) {
    final asset = _zoomedAsset;
    final videoRatio = asset?.kind == MediaKind.video ? _video.initializedAspectRatio : 0.0;
    return fitPreviewPhoto(view, asset: asset, videoRatio: videoRatio);
  }

  List<Widget> _zoomedLayers() {
    final idx = _zoomIndex;
    if (idx < 0) return const [];
    final asset = widget.items[idx];
    final prev = idx > 0 ? widget.items[idx - 1] : null;
    final next = idx + 1 < widget.items.length ? widget.items[idx + 1] : null;
    return [
      if (prev != null)
        buildPreviewNeighborLayer(asset: prev, side: -1, view: _view, pageStride: _pageStride, swipeDx: _zoom.swipeDx),
      if (next != null)
        buildPreviewNeighborLayer(asset: next, side: 1, view: _view, pageStride: _pageStride, swipeDx: _zoom.swipeDx),
      _zoomed(asset),
    ];
  }

  Widget _zoomed(MediaAsset asset) {
    final rect = _photoRect();
    final t = Curves.easeOutCubic.transform(_pop.value.clamp(0.0, 1.0));
    final visualScale = (1 + (_zoom.scale - 1) * t) * (1 + (_zoom.dismissScale - 1) * t);
    return Positioned(
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: IgnorePointer(
        child: Transform.scale(
          scale: visualScale,
          child: asset.kind == MediaKind.video
              ? OriginalVideoView(asset: asset, playback: _video.playbackFor(asset.id))
              : OriginalPhotoView(asset: asset, path: _originFor == asset.id ? _originPath : null),
        ),
      ),
    );
  }

  Rect _photoRect() {
    final t = Curves.easeOutCubic.transform(_pop.value.clamp(0.0, 1.0));
    final view = _view == Size.zero ? const Size(1, 1) : _view;
    final fitted = _fitPhoto(view);
    final dest = Rect.fromCenter(
      center: Offset(view.width / 2, view.height / 2) + (_zoom.pan + Offset(_zoom.swipeDx, _zoom.dismissDy)) * t,
      width: fitted.width,
      height: fitted.height,
    );
    final id = _zoomId;
    final render = id == null ? null : _keys[id]?.currentContext?.findRenderObject() as RenderBox?;
    final overlay = context.findRenderObject() as RenderBox?;
    if (render == null || !render.hasSize || overlay == null || !overlay.hasSize) return dest;
    final origin = overlay.globalToLocal(render.localToGlobal(Offset.zero));
    final card = origin & render.size;
    return Rect.lerp(card, dest, t)!;
  }

  String? _hitCard(Offset global) {
    for (final item in widget.items.reversed) {
      final box = _keys[item.id]?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final local = box.globalToLocal(global);
      if (local.dx >= 0 && local.dy >= 0 && local.dx <= box.size.width && local.dy <= box.size.height) {
        return item.id;
      }
    }
    return null;
  }

  void _down(PointerDownEvent event) {
    final secondary = (event.buttons & kSecondaryMouseButton) != 0;
    if (secondary) {
      if (_zoomId != null) {
        if (_inScrubber(event.position)) return;
        if (_isPC && _photoReady) _zoom.startRightPan(event.pointer, event.position);
        return;
      }
      if (_spread.value < 0.98 || _inBar(event.position)) return;
      final id = _hitCard(event.position);
      if (id == null) return;
      _held = true;
      _toggleFlip(id);
      return;
    }
    if (_inBar(event.position) && _zoomId == null) return;
    if (_zoomId != null && _inScrubber(event.position)) return;
    _pointers[event.pointer] = event.position;
    if (_pointers.length == 1) {
      _dragged = false;
      _held = false;
      _travel = 0;
      _zoom.onSinglePrimaryDown(event);
      _cancelHold();
      _cancelSnap();
      if (_zoomId == null) {
        _snapStartOffset = _offset;
        _gridDownPos = event.position;
        _gridAxis = 0;
        _gridDismissDy = 0;
      }
      if (_zoomId == null && _spread.value >= 0.98) {
        final id = _hitCard(event.position);
        if (id != null) {
          _holdId = id;
          _hold = Timer(const Duration(milliseconds: 480), () {
            if (!mounted || _holdId != id || _zoomId != null) return;
            _held = true;
            _toggleFlip(id);
          });
        }
      }
    }
    if (_pointers.length >= 2) {
      _cancelHold();
      _zoom.onMultiTouchDown(photoReady: _photoReady, localPoints: _localPointerList());
    }
  }

  void _move(PointerMoveEvent event) {
    if (_zoom.updateRightPan(
      event: event,
      photoReady: _zoomId != null && _photoReady,
      viewSize: _view,
      fittedSize: _fitPhoto(_view),
    )) {
      return;
    }
    final previous = _pointers[event.pointer];
    if (previous == null) return;
    _pointers[event.pointer] = event.position;
    final delta = event.position - previous;
    _travel += delta.distance;
    if (_travel >= 8) _cancelHold();
    if (_pointers.length >= 2 && _photoReady) {
      if (_zoom.updatePinch(
        localPoints: _localPointerList(),
        viewSize: _view,
        fittedSize: _fitPhoto(_view),
      )) {
        _dragged = true;
        return;
      }
    }
    if (_zoomId != null) {
      if (!_photoReady) {
        if (_travel >= 8) _dragged = true;
        return;
      }
      if (_isMobile) {
        if (_pointers.length != 1) return;
        final idx = _zoomIndex;
        if (_zoom.updateSingleSwipe(
          event,
          canSwipeLeft: idx >= 0 && idx + 1 < widget.items.length,
          canSwipeRight: idx > 0,
        )) {
          _dragged = true;
        } else if (_travel >= 8) {
          _dragged = true;
        }
        return;
      }
      if (_travel >= 8) _dragged = true;
      return;
    }
    if (!_dragged && _travel < 8) return;
    _dragged = true;
    if (_isMobile && _pointers.length == 1 && _gridDownPos != null) {
      final total = event.position - _gridDownPos!;
      if (_gridAxis == 0) {
        _gridAxis = (total.dy >= 8 && total.dy >= total.dx.abs() * 0.6) ? 2 : 1;
      }
      if (_gridAxis == 2) {
        setState(() => _gridDismissDy = math.max(0.0, total.dy));
        return;
      }
    }
    setState(() {
      _offset = (_offset - delta.dx).clamp(0.0, _maxOffset);
    });
  }

  void _up(PointerEvent event) {
    if (_zoom.endRightPan(event.pointer)) return;
    if (!_pointers.containsKey(event.pointer)) return;
    final wasDrag = _dragged || _travel >= 8;
    final held = _held;
    final wasDismissing = _zoom.dismissing;
    final wasSwipingHorizontal = _zoom.swipingHorizontal;
    _pointers.remove(event.pointer);
    _zoom.onPointersChanged(photoReady: _photoReady, remainingLocalPoints: _localPointerList());
    _cancelHold();
    if (_zoomId == null && _pointers.isEmpty) {
      final wasGridDismiss = _gridAxis == 2;
      final dismissDy = _gridDismissDy;
      _gridAxis = 0;
      _gridDownPos = null;
      if (wasGridDismiss) {
        if (event is PointerUpEvent && dismissDy >= 64) {
          _requestClose();
        } else if (_gridDismissDy != 0) {
          setState(() => _gridDismissDy = 0);
        }
      } else {
        _snapOffset();
      }
    }
    if (_spread.value < 0.98) return;
    if (_zoomId != null) {
      if (_pointers.isNotEmpty) return;
      final reduce = MediaQuery.disableAnimationsOf(context);
      if (!_photoReady) {
        _zoom.finishDismissAttempt(disableAnimations: reduce);
        _zoom.finishHorizontalSwipe(disableAnimations: reduce);
        return;
      }
      if (_isMobile) {
        if (wasDismissing) {
          if (_zoom.shouldCommitDismiss(event)) {
            _leavePhoto();
          } else {
            _zoom.finishDismissAttempt(disableAnimations: reduce);
          }
          return;
        }
        if (wasSwipingHorizontal) {
          final step = _zoom.horizontalSwipeStep(event);
          final idx = _zoomIndex;
          final canStep = step != 0 && idx >= 0 && idx + step >= 0 && idx + step < widget.items.length;
          if (canStep) {
            _zoom.animateHorizontalSwipe(
              targetDx: -step * _pageStride,
              disableAnimations: reduce,
              onComplete: () {
                if (mounted) _stepPhoto(step);
              },
            );
          } else {
            _zoom.finishHorizontalSwipe(disableAnimations: reduce);
          }
          return;
        }
        if (!wasDrag && !held && event is PointerUpEvent) {
          if (!_insidePhoto(event.position)) {
            _leavePhoto();
            return;
          }
          final asset = _zoomedAsset;
          if (asset != null && asset.kind == MediaKind.video) {
            _video.togglePlayPause(asset);
          }
        }
        return;
      }
      // Desktop (macOS & PC): single click anywhere (except scrubber bar) exits preview.
      if (!wasDrag && !held && event is PointerUpEvent) {
        _leavePhoto();
      }
      return;
    }
    if (wasDrag || held || _pointers.isNotEmpty) return;
    if (_inBar(event.position)) return;
    final located = _locateOwner(event.position);
    if (located != null) {
      final reveal = widget.onReveal;
      if (reveal != null) {
        MediaAsset? asset;
        for (final item in widget.items) {
          if (item.id == located) asset = item;
        }
        if (asset != null) reveal(asset);
      }
      return;
    }
    final id = _hitCard(event.position);
    if (id == null) {
      _requestClose();
      return;
    }
    _openPhoto(id);
  }

  String? _locateOwner(Offset global) {
    for (final entry in _locateKeys.entries) {
      final box = entry.value.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final local = box.globalToLocal(global);
      if (local.dx >= 0 && local.dy >= 0 && local.dx <= box.size.width && local.dy <= box.size.height) {
        return entry.key;
      }
    }
    return null;
  }

  void _signal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (_spread.value < 0.98) return;
    if (_inBar(event.position) && _zoomId == null) return;
    if (_zoomId != null) {
      if (!_photoReady || _inScrubber(event.position)) return;
      _zoom.onScrollZoom(
        scrollDeltaDy: event.scrollDelta.dy,
        localFocal: _globalToLocal(event.position),
        viewSize: _view,
        fittedSize: _fitPhoto(_view),
      );
      return;
    }
    final delta = event.scrollDelta.dx.abs() >= event.scrollDelta.dy.abs()
        ? event.scrollDelta.dx
        : event.scrollDelta.dy;
    if (delta == 0) return;
    _snapStartOffset ??= _offset;
    setState(() {
      _offset = (_offset + delta).clamp(0.0, _maxOffset);
    });
    _scheduleSnap();
  }

  void _panZoomStart(PointerPanZoomStartEvent event) {
    if (_spread.value < 0.98 ||
        (_inBar(event.position) && _zoomId == null) ||
        (_zoomId != null && _inScrubber(event.position))) {
      _panZoomActive = false;
      return;
    }
    _panZoomActive = true;
    _zoom.onTrackpadStart();
    _cancelHold();
    _cancelSnap();
    if (_zoomId == null) _snapStartOffset = _offset;
  }

  void _panZoomUpdate(PointerPanZoomUpdateEvent event) {
    if (!_panZoomActive || _spread.value < 0.98) return;
    if (_zoomId != null) {
      if (!_photoReady) return;
      _zoom.onTrackpadUpdate(
        eventScale: event.scale,
        panDelta: event.panDelta,
        localFocal: _globalToLocal(event.position),
        viewSize: _view,
        fittedSize: _fitPhoto(_view),
      );
      return;
    }
    if (event.panDelta.dx == 0) return;
    setState(() {
      _offset = (_offset - event.panDelta.dx).clamp(0.0, _maxOffset);
    });
  }

  void _panZoomEnd(PointerPanZoomEndEvent event) {
    if (!_panZoomActive) return;
    _panZoomActive = false;
    _zoom.onTrackpadEnd();
    if (_zoomId == null) _snapOffset();
  }

  void _cancelSnap() {
    _snapGen += 1;
    _snapWait?.cancel();
    _snapWait = null;
  }

  void _scheduleSnap() {
    _cancelSnap();
    _snapWait = Timer(const Duration(milliseconds: 90), () {
      _snapWait = null;
      if (mounted) _snapOffset();
    });
  }

  void _snapOffset() {
    final startOffset = _snapStartOffset;
    _snapStartOffset = null;
    final delta = startOffset == null ? 0.0 : _offset - startOffset;
    final target = snapPhotoEdge(_offset, _stride, _maxOffset, delta: delta);
    if ((target - _offset).abs() < 0.5) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _offset = target);
      return;
    }
    final from = _offset;
    final gen = ++_snapGen;
    final start = DateTime.now();
    void tick() {
      if (!mounted || gen != _snapGen) return;
      final raw = (DateTime.now().difference(start).inMilliseconds / 180).clamp(0.0, 1.0);
      final eased = 1 - math.pow(1 - raw, 3).toDouble();
      setState(() => _offset = from + (target - from) * eased);
      if (raw < 1) Timer(const Duration(milliseconds: 16), tick);
    }
    tick();
  }
}
