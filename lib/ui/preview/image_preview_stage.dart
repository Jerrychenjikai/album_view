import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'preview_gesture_controller.dart';

/// Computes a `BoxFit.contain`-style fitted size for an item with [aspectRatio]
/// inside [viewport], bounded by [widthFraction] and [heightFraction].
Size fitPreviewAspect(
  Size viewport,
  double aspectRatio, {
  double widthFraction = 1.0,
  double heightFraction = 1.0,
}) {
  final safeRatio = aspectRatio > 0 ? aspectRatio : 1.5;
  final maxW = viewport.width * widthFraction;
  final maxH = viewport.height * heightFraction;
  var w = maxW;
  var h = w / safeRatio;
  if (h > maxH) {
    h = maxH;
    w = h * safeRatio;
  }
  return Size(w, h);
}

/// Reusable interactive image preview stage built on [PreviewGestureController].
///
/// Supports:
/// - Horizontal swipe navigation between neighboring items with preloaded
///   off-screen left/right pages and rubber-band boundary feedback.
/// - Single-finger pan when zoomed beyond viewport bounds (per-axis independent)
///   with rubber-band edge damping and edge-to-swipe handoff.
/// - Two-finger pinch-to-zoom and focal-point pan on touch devices.
/// - Double-tap (touch) / left double-click (desktop) zoom toggle (2x / 1x reset).
/// - Trackpad two-finger pan-zoom, mouse wheel zoom, and right-drag pan on desktop.
/// - Optional single-finger swipe-down dismiss and hero-style pop transitions.
/// - Seamless in-place item replacement (pair with `SeamlessPreviewImage`).
class ImagePreviewStage extends StatefulWidget {
  static const Duration doubleTapTimeout = Duration(milliseconds: 260);
  static const double doubleTapSlop = 36.0;

  final int itemCount;
  final int currentIndex;
  final ValueChanged<int> onStep;
  final Widget Function(BuildContext context, int index, {required bool isCurrent}) itemBuilder;

  /// Optional external controller. When omitted, the stage creates and owns one.
  final PreviewGestureController? controller;

  /// Computes the fitted size of the item at [index] inside [viewport].
  /// Used for accurate pan clamping and active/neighbor positioning.
  final Size Function(Size viewport, int index)? itemSizeBuilder;

  /// Optional key attached to off-screen neighbor `Positioned` widgets.
  final Key? Function(int index)? neighborKeyBuilder;

  /// Optional pop/hero transition progress in `[0, 1]`. Defaults to `1.0`.
  final double transitionProgress;

  /// Optional origin rect (in stage-local coordinates) to interpolate from/to
  /// using [transitionProgress].
  final Rect? originRect;

  /// Whether interactive gestures (zoom, pan, swipe, tap) are enabled.
  final bool enabled;

  /// Enables single-pointer panning when zoomed edges exceed viewport bounds.
  final bool enableSinglePointerPan;

  /// Enables single-pointer horizontal swipe to switch items.
  final bool enableHorizontalSwipe;

  /// Enables single-pointer downward swipe to dismiss via [onDismiss].
  final bool enableDismissSwipe;

  /// Enables right-mouse-button drag to pan. Defaults to all desktop platforms (non-mobile).
  final bool? enableRightDragPan;

  /// Enables mouse wheel / scroll zoom.
  final bool enableScrollZoom;

  /// Enables trackpad two-finger pan-zoom.
  final bool enableTrackpadPanZoom;

  /// Enables trackpad two-finger horizontal swipe to switch items.
  final bool enableTrackpadHorizontalSwipe;

  /// Enables trackpad two-finger downward swipe to dismiss via [onDismiss].
  final bool enableTrackpadDismiss;

  /// Enables double-tap (touch) / left-button double-click (desktop) to reset
  /// zoom & pan, or zoom in to [doubleTapScale] when already reset.
  final bool enableDoubleTapZoom;

  /// Target scale used when double-tapping from the reset (`1.0`) state.
  final double doubleTapScale;

  /// Clip behavior for the preview viewport. Defaults to [Clip.hardEdge].
  final Clip clipBehavior;

  /// Optional hit-test exclusion predicate in global coordinates (e.g. an overlay bar).
  final bool Function(Offset globalPosition)? shouldIgnorePointer;

  /// Called when a swipe-down dismiss gesture crosses the commit threshold.
  final VoidCallback? onDismiss;

  /// Called on a clean primary tap/click (no drag or multi-touch).
  final void Function(Offset globalPosition, {required bool insideItem})? onTap;

  const ImagePreviewStage({
    super.key,
    required this.itemCount,
    required this.currentIndex,
    required this.onStep,
    required this.itemBuilder,
    this.controller,
    this.itemSizeBuilder,
    this.neighborKeyBuilder,
    this.transitionProgress = 1.0,
    this.originRect,
    this.enabled = true,
    this.enableSinglePointerPan = true,
    this.enableHorizontalSwipe = true,
    this.enableDismissSwipe = false,
    this.enableRightDragPan,
    this.enableScrollZoom = true,
    this.enableTrackpadPanZoom = true,
    this.enableTrackpadHorizontalSwipe = true,
    this.enableTrackpadDismiss = false,
    this.enableDoubleTapZoom = true,
    this.doubleTapScale = 2.0,
    this.clipBehavior = Clip.hardEdge,
    this.shouldIgnorePointer,
    this.onDismiss,
    this.onTap,
  });

  @override
  State<ImagePreviewStage> createState() => _ImagePreviewStageState();
}

class _ImagePreviewStageState extends State<ImagePreviewStage> with TickerProviderStateMixin {
  PreviewGestureController? _ownedController;
  final Map<int, Offset> _pointers = {};
  double _travel = 0;
  bool _dragged = false;
  bool _panZoomActive = false;
  Size _view = Size.zero;
  Timer? _singleTapTimer;
  Duration? _lastTapTimeStamp;
  Offset? _lastTapGlobalPos;

  PreviewGestureController get _controller => widget.controller ?? _ownedController!;

  bool get _canStepPrev => widget.currentIndex > 0;
  bool get _canStepNext => widget.currentIndex + 1 < widget.itemCount;

  bool get _rightDragPanEnabled {
    if (widget.enableRightDragPan != null) return widget.enableRightDragPan!;
    final platform = defaultTargetPlatform;
    return platform != TargetPlatform.iOS && platform != TargetPlatform.android;
  }

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _ownedController = PreviewGestureController(vsync: this);
    }
    _controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(ImagePreviewStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownedController)?.removeListener(_onControllerChanged);
      if (widget.controller == null && _ownedController == null) {
        _ownedController = PreviewGestureController(vsync: this);
      }
      _controller.addListener(_onControllerChanged);
    }
    if (oldWidget.currentIndex != widget.currentIndex || !widget.enabled) {
      _clearTapTracking();
    }
  }

  @override
  void dispose() {
    _singleTapTimer?.cancel();
    _controller.removeListener(_onControllerChanged);
    _ownedController?.dispose();
    super.dispose();
  }

  void _clearTapTracking() {
    _singleTapTimer?.cancel();
    _singleTapTimer = null;
    _lastTapTimeStamp = null;
    _lastTapGlobalPos = null;
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  Size _safeView(Size view) => view == Size.zero ? const Size(1, 1) : view;

  Size _fittedSizeFor(Size view, int index) {
    final safe = _safeView(view);
    if (index < 0 || index >= widget.itemCount) return safe;
    return widget.itemSizeBuilder?.call(safe, index) ?? safe;
  }

  Offset _globalToLocal(Offset global) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return global;
    return box.globalToLocal(global);
  }

  List<Offset> _localPointerList() => _pointers.values.map(_globalToLocal).toList();

  Rect _activeRect(Size view, int index, double t) {
    final safe = _safeView(view);
    final fitted = _fittedSizeFor(safe, index);
    final dest = Rect.fromCenter(
      center: Offset(safe.width / 2, safe.height / 2) +
          (_controller.pan + Offset(_controller.swipeDx, _controller.dismissDy)) * t,
      width: fitted.width,
      height: fitted.height,
    );
    final origin = widget.originRect;
    if (origin == null) return dest;
    return Rect.lerp(origin, dest, t)!;
  }

  bool _insideActiveItem(Offset global) {
    if (widget.currentIndex < 0 || widget.currentIndex >= widget.itemCount) return false;
    final local = _globalToLocal(global);
    final t = widget.transitionProgress.clamp(0.0, 1.0);
    final rect = _activeRect(_view, widget.currentIndex, t);
    final visualScale = (1 + (_controller.scale - 1) * t) * (1 + (_controller.dismissScale - 1) * t);
    final hit = Rect.fromCenter(
      center: rect.center,
      width: rect.width * visualScale,
      height: rect.height * visualScale,
    );
    return hit.contains(local);
  }

  void _onPointerDown(PointerDownEvent event) {
    if (widget.shouldIgnorePointer?.call(event.position) ?? false) return;
    final secondary = (event.buttons & kSecondaryMouseButton) != 0;
    if (secondary) {
      _clearTapTracking();
      if (_rightDragPanEnabled && widget.enabled) {
        _controller.startRightPan(event.pointer, event.position);
      }
      return;
    }
    if (event.kind == PointerDeviceKind.mouse && (event.buttons & kPrimaryMouseButton) == 0) {
      return;
    }
    _singleTapTimer?.cancel();
    _singleTapTimer = null;
    _pointers[event.pointer] = event.position;
    if (_pointers.length == 1) {
      _dragged = false;
      _travel = 0;
      _controller.onSinglePrimaryDown(event);
    }
    if (_pointers.length >= 2) {
      _clearTapTracking();
      _controller.onMultiTouchDown(photoReady: widget.enabled, localPoints: _localPointerList());
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (_controller.updateRightPan(
      event: event,
      photoReady: widget.enabled,
      viewSize: _view,
      fittedSize: _fittedSizeFor(_view, widget.currentIndex),
    )) {
      return;
    }
    final previous = _pointers[event.pointer];
    if (previous == null) return;
    _pointers[event.pointer] = event.position;
    _travel += (event.position - previous).distance;
    if (_pointers.length >= 2 && widget.enabled) {
      if (_controller.updatePinch(
        localPoints: _localPointerList(),
        viewSize: _view,
        fittedSize: _fittedSizeFor(_view, widget.currentIndex),
      )) {
        _dragged = true;
        return;
      }
    }
    if (!widget.enabled) {
      if (_travel >= 8) _dragged = true;
      return;
    }
    if (_pointers.length == 1 &&
        (widget.enableSinglePointerPan || widget.enableHorizontalSwipe || widget.enableDismissSwipe)) {
      if (_controller.updateSingleDrag(
        event,
        viewSize: _view,
        fittedSize: _fittedSizeFor(_view, widget.currentIndex),
        canSwipeLeft: _canStepNext,
        canSwipeRight: _canStepPrev,
        allowPan: widget.enableSinglePointerPan,
        allowHorizontalSwipe: widget.enableHorizontalSwipe,
        allowDismiss: widget.enableDismissSwipe,
      )) {
        _dragged = true;
      } else if (_travel >= 8) {
        _dragged = true;
      }
      return;
    }
    if (_travel >= 8) _dragged = true;
  }

  void _onPointerEnd(PointerEvent event) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final fitted = _fittedSizeFor(_view, widget.currentIndex);
    if (_controller.endRightPan(
      event.pointer,
      viewSize: _view,
      fittedSize: fitted,
      disableAnimations: reduce,
    )) {
      return;
    }
    if (!_pointers.containsKey(event.pointer)) return;
    final wasDrag = _dragged || _travel >= 8;
    final wasMultiTouch = _controller.usedMultiTouch;
    final hadSingleDrag =
        _controller.dismissing || _controller.swipingHorizontal || _controller.panningSingle;
    _pointers.remove(event.pointer);
    _controller.onPointersChanged(
      photoReady: widget.enabled,
      remainingLocalPoints: _localPointerList(),
    );
    if (_pointers.isNotEmpty) return;

    if (!widget.enabled) {
      _clearTapTracking();
      _controller.springBackDismiss(disableAnimations: reduce);
      _controller.springBackSwipe(disableAnimations: reduce);
      _controller.springBackPanIfNeeded(
        viewSize: _view,
        fittedSize: fitted,
        disableAnimations: reduce,
      );
      return;
    }
    if (hadSingleDrag) {
      _clearTapTracking();
      _controller.finishSingleDrag(
        event,
        viewSize: _view,
        fittedSize: fitted,
        canStepPrev: _canStepPrev,
        canStepNext: _canStepNext,
        pageStride: PreviewGestureController.pageStrideFor(_view.width),
        disableAnimations: reduce,
        onDismiss: widget.onDismiss,
        onCommitStep: (step) {
          if (!mounted) return;
          _controller.resetAll();
          widget.onStep(step);
        },
      );
      return;
    }
    if (!wasDrag && !wasMultiTouch && event is PointerUpEvent) {
      final insideItem = _insideActiveItem(event.position);
      if (widget.enableDoubleTapZoom && insideItem) {
        final prevTime = _lastTapTimeStamp;
        final prevPos = _lastTapGlobalPos;
        if (prevTime != null &&
            prevPos != null &&
            event.timeStamp >= prevTime &&
            (event.timeStamp - prevTime) <= ImagePreviewStage.doubleTapTimeout &&
            (event.position - prevPos).distance <= ImagePreviewStage.doubleTapSlop) {
          _clearTapTracking();
          _controller.toggleDoubleTapZoom(
            localFocal: _globalToLocal(event.position),
            viewSize: _view,
            fittedSize: fitted,
            disableAnimations: reduce,
            doubleTapScale: widget.doubleTapScale,
          );
          return;
        }
        _lastTapTimeStamp = event.timeStamp;
        _lastTapGlobalPos = event.position;
        if (widget.onTap != null) {
          final tapPos = event.position;
          _singleTapTimer?.cancel();
          _singleTapTimer = Timer(ImagePreviewStage.doubleTapTimeout, () {
            _singleTapTimer = null;
            if (!mounted || !widget.enabled) return;
            widget.onTap?.call(tapPos, insideItem: true);
          });
        }
        return;
      }
      _clearTapTracking();
      widget.onTap?.call(event.position, insideItem: insideItem);
    } else {
      _clearTapTracking();
    }
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (!widget.enableScrollZoom || !widget.enabled || event is! PointerScrollEvent) return;
    if (widget.shouldIgnorePointer?.call(event.position) ?? false) return;
    _clearTapTracking();
    _controller.onScrollZoom(
      scrollDeltaDy: event.scrollDelta.dy,
      localFocal: _globalToLocal(event.position),
      viewSize: _view,
      fittedSize: _fittedSizeFor(_view, widget.currentIndex),
    );
  }

  void _onPanZoomStart(PointerPanZoomStartEvent event) {
    if (!widget.enableTrackpadPanZoom || (widget.shouldIgnorePointer?.call(event.position) ?? false)) {
      _panZoomActive = false;
      return;
    }
    _clearTapTracking();
    _panZoomActive = true;
    _controller.onTrackpadStart(event.timeStamp);
  }

  void _onPanZoomUpdate(PointerPanZoomUpdateEvent event) {
    if (!_panZoomActive || !widget.enabled) return;
    _controller.onTrackpadUpdate(
      eventScale: event.scale,
      pan: event.pan,
      panDelta: event.panDelta,
      localFocal: _globalToLocal(event.position),
      viewSize: _view,
      fittedSize: _fittedSizeFor(_view, widget.currentIndex),
      timeStamp: event.timeStamp,
      canSwipeLeft: _canStepNext,
      canSwipeRight: _canStepPrev,
      allowHorizontalSwipe: widget.enableTrackpadHorizontalSwipe,
      allowDismiss: widget.enableTrackpadDismiss,
    );
  }

  void _onPanZoomEnd(PointerPanZoomEndEvent event) {
    if (!_panZoomActive) return;
    _panZoomActive = false;
    final reduce = MediaQuery.disableAnimationsOf(context);
    _controller.onTrackpadEnd(
      viewSize: _view,
      fittedSize: _fittedSizeFor(_view, widget.currentIndex),
      canStepPrev: _canStepPrev,
      canStepNext: _canStepNext,
      pageStride: PreviewGestureController.pageStrideFor(_view.width),
      disableAnimations: reduce,
      onDismiss: widget.onDismiss,
      onCommitStep: (step) {
        if (!mounted) return;
        _controller.resetAll();
        widget.onStep(step);
      },
    );
  }

  Widget _buildNeighbor(BuildContext context, Size view, int index, int side, double pageStride) {
    final safe = _safeView(view);
    final fitted = _fittedSizeFor(safe, index);
    final rect = Rect.fromCenter(
      center: Offset(safe.width / 2 + side * pageStride + _controller.swipeDx, safe.height / 2),
      width: fitted.width,
      height: fitted.height,
    );
    return Positioned(
      key: widget.neighborKeyBuilder?.call(index),
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: IgnorePointer(
        child: widget.itemBuilder(context, index, isCurrent: false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.currentIndex;
    if (widget.itemCount <= 0 || current < 0 || current >= widget.itemCount) {
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final view = Size(
          constraints.maxWidth > 0 ? constraints.maxWidth : 1,
          constraints.maxHeight > 0 ? constraints.maxHeight : 1,
        );
        _view = view;
        final pageStride = PreviewGestureController.pageStrideFor(view.width);
        final t = widget.transitionProgress.clamp(0.0, 1.0);
        final rect = _activeRect(view, current, t);
        final visualScale = (1 + (_controller.scale - 1) * t) * (1 + (_controller.dismissScale - 1) * t);

        final stack = Stack(
          fit: StackFit.expand,
          clipBehavior: widget.clipBehavior,
          children: [
            if (_canStepPrev) _buildNeighbor(context, view, current - 1, -1, pageStride),
            if (_canStepNext) _buildNeighbor(context, view, current + 1, 1, pageStride),
            Positioned(
              left: rect.left,
              top: rect.top,
              width: rect.width,
              height: rect.height,
              child: IgnorePointer(
                child: Transform.scale(
                  scale: visualScale,
                  child: widget.itemBuilder(context, current, isCurrent: true),
                ),
              ),
            ),
          ],
        );

        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerEnd,
          onPointerCancel: _onPointerEnd,
          onPointerSignal: _onPointerSignal,
          onPointerPanZoomStart: _onPanZoomStart,
          onPointerPanZoomUpdate: _onPanZoomUpdate,
          onPointerPanZoomEnd: _onPanZoomEnd,
          child: widget.clipBehavior == Clip.none
              ? stack
              : ClipRect(clipBehavior: widget.clipBehavior, child: stack),
        );
      },
    );
  }
}
