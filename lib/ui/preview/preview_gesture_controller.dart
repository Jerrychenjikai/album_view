import 'dart:math' as math;

import 'package:flutter/material.dart';

enum _SingleDragMode {
  none,
  pan,
  swipeH,
  dismissV,
}

enum _TrackpadMode {
  none,
  zoomPan,
  swipeH,
  dismissV,
}

/// Unified gesture controller for interactive image previews.
///
/// Merges horizontal page-switch swiping, two-finger pinch zoom & pan,
/// single-finger pan with strict per-axis viewport bounds + rubber-band damping,
/// edge-to-swipe handoff, double-tap zoom toggle, optional swipe-down dismiss,
/// and desktop trackpad/wheel/right-drag interactions into a single state machine.
class PreviewGestureController extends ChangeNotifier {
  static const double pageGap = 24.0;
  static const double swipeDragThreshold = 48.0;
  static const double swipeFlingMinDistance = 18.0;
  static const double swipeFlingMinVelocity = 300.0;
  static const double boundaryDamping = 0.35;
  static const double _edgeEpsilon = 1.0;
  static const Duration swipeAnimationDuration = Duration(milliseconds: 220);
  static const Duration panSpringDuration = Duration(milliseconds: 200);
  static const Duration zoomAnimationDuration = Duration(milliseconds: 220);
  static const Duration dismissResetDuration = Duration(milliseconds: 180);

  double _scale = 1.0;
  Offset _pan = Offset.zero;
  double _swipeDx = 0.0;
  double _dismissDy = 0.0;

  // Single-pointer gesture tracking
  _SingleDragMode _dragMode = _SingleDragMode.none;
  Offset? _downPos;
  Offset? _lastMovePos;
  Duration? _lastMoveTime;
  Offset _startPan = Offset.zero;
  double _velocityX = 0.0;
  double _velocityY = 0.0;

  // Multi-touch pinch tracking
  _PinchAnchor? _pinch;
  bool _usedMultiTouch = false;

  // Desktop right-drag & trackpad tracking
  int? _rightPanPointer;
  Offset? _rightPanDownPos;
  Offset _rightPanStartPan = Offset.zero;
  double _panZoomScale = 1.0;
  _TrackpadMode _trackpadMode = _TrackpadMode.none;
  Offset _trackpadStartPan = Offset.zero;
  Duration? _trackpadLastTime;

  // Animation endpoints
  double _swipeFrom = 0.0;
  double _swipeTo = 0.0;
  VoidCallback? _onSwipeComplete;
  Offset _panSpringFrom = Offset.zero;
  Offset _panSpringTo = Offset.zero;
  double _dismissResetFrom = 0.0;
  double _zoomFromScale = 1.0;
  double _zoomToScale = 1.0;
  Offset _zoomFromPan = Offset.zero;
  Offset _zoomToPan = Offset.zero;

  late final AnimationController _swipeAnim;
  late final AnimationController _panSpringAnim;
  late final AnimationController _dismissResetAnim;
  late final AnimationController _zoomAnim;

  PreviewGestureController({required TickerProvider vsync}) {
    _swipeAnim = AnimationController(vsync: vsync, duration: swipeAnimationDuration)
      ..addListener(() {
        final eased = Curves.easeOutCubic.transform(_swipeAnim.value);
        _swipeDx = _swipeFrom + (_swipeTo - _swipeFrom) * eased;
        notifyListeners();
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          final cb = _onSwipeComplete;
          _onSwipeComplete = null;
          cb?.call();
        }
      });

    _panSpringAnim = AnimationController(vsync: vsync, duration: panSpringDuration)
      ..addListener(() {
        final eased = Curves.easeOutCubic.transform(_panSpringAnim.value);
        _pan = Offset.lerp(_panSpringFrom, _panSpringTo, eased)!;
        notifyListeners();
      });

    _dismissResetAnim = AnimationController(vsync: vsync, duration: dismissResetDuration)
      ..addListener(() {
        final eased = Curves.easeOutCubic.transform(_dismissResetAnim.value);
        _dismissDy = _dismissResetFrom * (1 - eased);
        notifyListeners();
      });

    _zoomAnim = AnimationController(vsync: vsync, duration: zoomAnimationDuration)
      ..addListener(() {
        final eased = Curves.easeOutCubic.transform(_zoomAnim.value);
        _scale = _zoomFromScale + (_zoomToScale - _zoomFromScale) * eased;
        _pan = Offset.lerp(_zoomFromPan, _zoomToPan, eased)!;
        notifyListeners();
      });
  }

  /// Distance between neighboring page centers for a viewport of [viewportWidth].
  static double pageStrideFor(double viewportWidth) =>
      (viewportWidth <= 0 ? 1.0 : viewportWidth) + pageGap;

  /// Maximum allowed horizontal pan offset so the image's left/right edges
  /// never pull inside the viewport. Returns `0` when the scaled image width
  /// fits within [viewSize.width].
  static double maxPanX(double scale, {required Size viewSize, required Size fittedSize}) {
    if (viewSize == Size.zero) return 0.0;
    return math.max(0.0, (fittedSize.width * scale - viewSize.width) / 2);
  }

  /// Maximum allowed vertical pan offset so the image's top/bottom edges
  /// never pull inside the viewport. Returns `0` when the scaled image height
  /// fits within [viewSize.height].
  static double maxPanY(double scale, {required Size viewSize, required Size fittedSize}) {
    if (viewSize == Size.zero) return 0.0;
    return math.max(0.0, (fittedSize.height * scale - viewSize.height) / 2);
  }

  double get scale => _scale;
  Offset get pan => _pan;
  double get swipeDx => _swipeDx;
  double get dismissDy => _dismissDy;
  bool get dismissing => _dragMode == _SingleDragMode.dismissV || _trackpadMode == _TrackpadMode.dismissV;
  bool get swipingHorizontal =>
      _dragMode == _SingleDragMode.swipeH || _trackpadMode == _TrackpadMode.swipeH || _swipeDx != 0;
  bool get panningSingle => _dragMode == _SingleDragMode.pan;
  bool get isSwipeAnimating => _swipeAnim.isAnimating;
  bool get usedMultiTouch => _usedMultiTouch;
  int? get rightPanPointer => _rightPanPointer;
  bool get isZoomReset => _scale <= 1.001 && _pan.distance <= 0.5;

  double get dismissFade => 1 - (_dismissDy / 360).clamp(0.0, 1.0).toDouble() * 0.7;
  double get dismissScale => (1 - (_dismissDy / 1200)).clamp(0.84, 1.0).toDouble();

  /// Clamps [pan] strictly to the viewport-contained bounds for each axis independently.
  Offset clampPan(Offset pan, double scale, {required Size viewSize, required Size fittedSize}) {
    if (viewSize == Size.zero) return pan;
    final maxX = maxPanX(scale, viewSize: viewSize, fittedSize: fittedSize);
    final maxY = maxPanY(scale, viewSize: viewSize, fittedSize: fittedSize);
    return Offset(pan.dx.clamp(-maxX, maxX), pan.dy.clamp(-maxY, maxY));
  }

  /// Applies rubber-band damping beyond [maxAxis] when panning an axis whose
  /// image edges exceed the viewport; locks to `0` when `maxAxis == 0`.
  double _dampAxis(double raw, double maxAxis) {
    if (maxAxis <= 0.5) return 0.0;
    if (raw > maxAxis) return maxAxis + (raw - maxAxis) * boundaryDamping;
    if (raw < -maxAxis) return -maxAxis + (raw + maxAxis) * boundaryDamping;
    return raw;
  }

  Offset _dampPan(Offset raw, double scale, {required Size viewSize, required Size fittedSize}) {
    if (viewSize == Size.zero) return raw;
    final maxX = maxPanX(scale, viewSize: viewSize, fittedSize: fittedSize);
    final maxY = maxPanY(scale, viewSize: viewSize, fittedSize: fittedSize);
    return Offset(_dampAxis(raw.dx, maxX), _dampAxis(raw.dy, maxY));
  }

  /// Immediately commits any in-flight page-transition animation so a new
  /// gesture starts cleanly on the destination item.
  void commitPendingSwipeAnimation() {
    if (_swipeAnim.isAnimating && _onSwipeComplete != null) {
      final pending = _onSwipeComplete;
      _onSwipeComplete = null;
      _swipeAnim.stop();
      pending?.call();
    }
  }

  /// Cancels any active horizontal swipe and snaps [swipeDx] back to `0`.
  void cancelHorizontalSwipe() {
    if (_dragMode == _SingleDragMode.swipeH) _dragMode = _SingleDragMode.none;
    _onSwipeComplete = null;
    if (_swipeDx != 0 || _swipeAnim.isAnimating) {
      _swipeAnim.stop();
      _swipeDx = 0;
      notifyListeners();
    }
  }

  /// Resets transform and all in-progress gesture state (called on open/close/switch).
  void resetAll({bool notify = false}) {
    _swipeAnim.stop();
    _panSpringAnim.stop();
    _dismissResetAnim.stop();
    _zoomAnim.stop();
    _onSwipeComplete = null;
    _scale = 1.0;
    _pan = Offset.zero;
    _swipeDx = 0.0;
    _dismissDy = 0.0;
    _dragMode = _SingleDragMode.none;
    _downPos = null;
    _lastMovePos = null;
    _lastMoveTime = null;
    _startPan = Offset.zero;
    _velocityX = 0.0;
    _velocityY = 0.0;
    _pinch = null;
    _usedMultiTouch = false;
    _rightPanPointer = null;
    _rightPanDownPos = null;
    _rightPanStartPan = Offset.zero;
    _panZoomScale = 1.0;
    _trackpadMode = _TrackpadMode.none;
    _trackpadStartPan = Offset.zero;
    _trackpadLastTime = null;
    if (notify) notifyListeners();
  }

  /// Clears active gesture handles while keeping `_scale`, `_pan`, `_dismissDy`
  /// intact so the close animation can interpolate smoothly back to the card.
  void clearActiveGestures() {
    _zoomAnim.stop();
    _panSpringAnim.stop();
    _onSwipeComplete = null;
    _rightPanPointer = null;
    _rightPanDownPos = null;
    _dragMode = _SingleDragMode.none;
    _trackpadMode = _TrackpadMode.none;
    _downPos = null;
    _lastMovePos = null;
    _lastMoveTime = null;
    _pinch = null;
  }

  // ---------------------------------------------------------------------------
  // Desktop right-button drag pan
  // ---------------------------------------------------------------------------

  void startRightPan(int pointer, Offset position) {
    _zoomAnim.stop();
    _panSpringAnim.stop();
    _rightPanPointer = pointer;
    _rightPanDownPos = position;
    _rightPanStartPan = _pan;
  }

  bool updateRightPan({
    required PointerMoveEvent event,
    required bool photoReady,
    required Size viewSize,
    required Size fittedSize,
  }) {
    if (event.pointer != _rightPanPointer) return false;
    final startPos = _rightPanDownPos;
    if (photoReady && startPos != null) {
      final raw = _rightPanStartPan + (event.position - startPos);
      _pan = _dampPan(raw, _scale, viewSize: viewSize, fittedSize: fittedSize);
      notifyListeners();
    }
    return true;
  }

  bool endRightPan(
    int pointer, {
    required Size viewSize,
    required Size fittedSize,
    required bool disableAnimations,
  }) {
    if (pointer != _rightPanPointer) return false;
    _rightPanPointer = null;
    _rightPanDownPos = null;
    springBackPanIfNeeded(
      viewSize: viewSize,
      fittedSize: fittedSize,
      disableAnimations: disableAnimations,
    );
    return true;
  }

  // ---------------------------------------------------------------------------
  // Single-pointer pan / edge-overflow horizontal swipe / vertical dismiss
  // ---------------------------------------------------------------------------

  void onSinglePrimaryDown(PointerDownEvent event) {
    commitPendingSwipeAnimation();
    _zoomAnim.stop();
    _panSpringAnim.stop();
    _pinch = null;
    _usedMultiTouch = false;
    _downPos = event.position;
    _lastMovePos = event.position;
    _lastMoveTime = event.timeStamp;
    _startPan = _pan;
    _dragMode = _SingleDragMode.none;
    _velocityX = 0.0;
    _velocityY = 0.0;
    var changed = false;
    if (_swipeAnim.isAnimating) {
      _swipeAnim.stop();
      _swipeDx = 0.0;
      changed = true;
    }
    if (_dismissResetAnim.isAnimating) {
      _dismissResetAnim.stop();
      _dismissDy = 0.0;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  /// Tracks single-pointer panning (within strict per-axis bounds with boundary
  /// damping), edge-to-swipe page switching, and optional downward dismiss.
  /// Returns `true` when an active drag mode is handling the pointer.
  bool updateSingleDrag(
    PointerMoveEvent event, {
    required Size viewSize,
    required Size fittedSize,
    bool canSwipeLeft = true,
    bool canSwipeRight = true,
    bool allowPan = true,
    bool allowHorizontalSwipe = true,
    bool allowDismiss = true,
  }) {
    if (_usedMultiTouch) return false;
    final start = _downPos;
    if (start == null) return false;

    final lastTime = _lastMoveTime;
    final lastPos = _lastMovePos;
    if (lastTime != null && lastPos != null) {
      final dtUs = (event.timeStamp - lastTime).inMicroseconds;
      if (dtUs > 0) {
        final instantVx = (event.position.dx - lastPos.dx) * 1e6 / dtUs;
        final instantVy = (event.position.dy - lastPos.dy) * 1e6 / dtUs;
        _velocityX = _velocityX * 0.5 + instantVx * 0.5;
        _velocityY = _velocityY * 0.5 + instantVy * 0.5;
      }
    }
    _lastMovePos = event.position;
    _lastMoveTime = event.timeStamp;

    final total = event.position - start;
    final maxX = maxPanX(_scale, viewSize: viewSize, fittedSize: fittedSize);
    final maxY = maxPanY(_scale, viewSize: viewSize, fittedSize: fittedSize);
    final canPanX = allowPan && maxX > 0.5;
    final canPanY = allowPan && maxY > 0.5;
    final startedAtLeftEdge = _startPan.dx <= -maxX + _edgeEpsilon;
    final startedAtRightEdge = _startPan.dx >= maxX - _edgeEpsilon;
    final startedAtTopEdge = _startPan.dy >= maxY - _edgeEpsilon;

    if (_dragMode == _SingleDragMode.none) {
      if (total.dx.abs() < 8 && total.dy.abs() < 8) return false;
      final mostlyHorizontal = total.dx.abs() > total.dy.abs();
      final mostlyDownward = total.dy >= 8 && total.dy >= total.dx.abs() * 0.6;

      if (allowHorizontalSwipe && mostlyHorizontal) {
        final pullingNextFromEdge = total.dx < 0 && (!canPanX || startedAtLeftEdge);
        final pullingPrevFromEdge = total.dx > 0 && (!canPanX || startedAtRightEdge);
        if (pullingNextFromEdge || pullingPrevFromEdge) {
          _dragMode = _SingleDragMode.swipeH;
        } else if (canPanX || canPanY) {
          _dragMode = _SingleDragMode.pan;
        }
      } else if (allowDismiss && mostlyDownward && (!canPanY || startedAtTopEdge)) {
        _dragMode = _SingleDragMode.dismissV;
      } else if (canPanX || canPanY) {
        _dragMode = _SingleDragMode.pan;
      } else if (allowHorizontalSwipe && mostlyHorizontal) {
        _dragMode = _SingleDragMode.swipeH;
      } else if (allowDismiss && mostlyDownward) {
        _dragMode = _SingleDragMode.dismissV;
      }
    }

    switch (_dragMode) {
      case _SingleDragMode.none:
        return false;

      case _SingleDragMode.dismissV:
        _dismissDy = math.max(0.0, total.dy);
        notifyListeners();
        return true;

      case _SingleDragMode.swipeH:
        final blocked = (total.dx < 0 && !canSwipeLeft) || (total.dx > 0 && !canSwipeRight);
        _swipeDx = blocked ? total.dx * boundaryDamping : total.dx;
        notifyListeners();
        return true;

      case _SingleDragMode.pan:
        final rawX = _startPan.dx + total.dx;
        final rawY = _startPan.dy + total.dy;
        double nextY;
        double nextDismissDy = 0.0;
        if (!canPanY) {
          nextY = 0.0;
        } else if (rawY > maxY && allowDismiss && startedAtTopEdge) {
          nextY = maxY;
          nextDismissDy = rawY - maxY;
        } else {
          nextY = _dampAxis(rawY, maxY);
        }
        double nextX;
        double nextSwipeDx = 0.0;

        if (!canPanX) {
          nextX = 0.0;
        } else if (rawX < -maxX && allowHorizontalSwipe && startedAtLeftEdge) {
          nextX = -maxX;
          final overflow = rawX + maxX;
          nextSwipeDx = canSwipeLeft ? overflow : overflow * boundaryDamping;
        } else if (rawX > maxX && allowHorizontalSwipe && startedAtRightEdge) {
          nextX = maxX;
          final overflow = rawX - maxX;
          nextSwipeDx = canSwipeRight ? overflow : overflow * boundaryDamping;
        } else {
          nextX = _dampAxis(rawX, maxX);
        }

        _pan = Offset(nextX, nextY);
        _swipeDx = nextSwipeDx;
        _dismissDy = nextDismissDy;
        notifyListeners();
        return true;
    }
  }

  /// Finishes an active single-pointer drag (pan spring-back, page switch commit
  /// or spring-back, or dismiss commit/spring-back).
  void finishSingleDrag(
    PointerEvent event, {
    required Size viewSize,
    required Size fittedSize,
    required bool canStepPrev,
    required bool canStepNext,
    required double pageStride,
    required bool disableAnimations,
    required void Function(int step) onCommitStep,
    VoidCallback? onDismiss,
  }) {
    final mode = _dragMode;
    final activeSwipeDx = _swipeDx;
    final activeDismissDy = _dismissDy;
    _dragMode = _SingleDragMode.none;
    _downPos = null;
    _lastMovePos = null;
    _lastMoveTime = null;

    if (mode == _SingleDragMode.dismissV || activeDismissDy > 0) {
      if (shouldCommitDismiss(event)) {
        onDismiss?.call();
      } else {
        springBackDismiss(disableAnimations: disableAnimations);
        springBackPanIfNeeded(
          viewSize: viewSize,
          fittedSize: fittedSize,
          disableAnimations: disableAnimations,
        );
      }
      return;
    }

    if (mode == _SingleDragMode.swipeH || activeSwipeDx != 0) {
      final step = evaluateSwipeStep(event);
      final canStep = (step < 0 && canStepPrev) || (step > 0 && canStepNext);
      if (canStep) {
        animateSwipeTo(
          targetDx: -step * pageStride,
          disableAnimations: disableAnimations,
          onComplete: () => onCommitStep(step),
        );
      } else {
        springBackSwipe(disableAnimations: disableAnimations);
        springBackPanIfNeeded(
          viewSize: viewSize,
          fittedSize: fittedSize,
          disableAnimations: disableAnimations,
        );
      }
      return;
    }

    springBackPanIfNeeded(
      viewSize: viewSize,
      fittedSize: fittedSize,
      disableAnimations: disableAnimations,
    );
  }

  // ---------------------------------------------------------------------------
  // Multi-touch pinch zoom & focal pan
  // ---------------------------------------------------------------------------

  void onMultiTouchDown({
    required bool photoReady,
    required List<Offset> localPoints,
  }) {
    _zoomAnim.stop();
    _panSpringAnim.stop();
    _usedMultiTouch = true;
    _dragMode = _SingleDragMode.none;
    cancelHorizontalSwipe();
    if (_dismissDy != 0) {
      _dismissResetAnim.stop();
      _dismissDy = 0.0;
      notifyListeners();
    }
    if (!photoReady) return;
    beginPinch(localPoints);
  }

  void beginPinch(List<Offset> localPoints) {
    if (localPoints.length < 2) {
      _pinch = null;
      return;
    }
    final p0 = localPoints[0];
    final p1 = localPoints[1];
    final dist = math.max(12.0, (p0 - p1).distance);
    final focal = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
    _pinch = _PinchAnchor(dist: dist, focal: focal, scale: _scale, pan: _pan);
  }

  bool updatePinch({
    required List<Offset> localPoints,
    required Size viewSize,
    required Size fittedSize,
  }) {
    final anchor = _pinch;
    if (anchor == null || localPoints.length < 2) return false;
    final p0 = localPoints[0];
    final p1 = localPoints[1];
    final dist = math.max(12.0, (p0 - p1).distance);
    final focal = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
    final nextScale = (anchor.scale * dist / anchor.dist).clamp(1.0, 6.0);
    final effectiveScale = nextScale <= 1.001 ? 1.0 : nextScale;
    final ratio = effectiveScale / anchor.scale;
    final center = Offset(viewSize.width / 2, viewSize.height / 2);
    final nextPan = anchor.pan * ratio + (focal - center) - (anchor.focal - center) * ratio;
    _scale = effectiveScale;
    _pan = clampPan(nextPan, _scale, viewSize: viewSize, fittedSize: fittedSize);
    notifyListeners();
    return true;
  }

  void onPointersChanged({
    required bool photoReady,
    required List<Offset> remainingLocalPoints,
  }) {
    if (remainingLocalPoints.length >= 2 && photoReady) {
      beginPinch(remainingLocalPoints);
    } else {
      _pinch = null;
    }
    if (remainingLocalPoints.isEmpty) {
      _downPos = null;
      _lastMovePos = null;
      _lastMoveTime = null;
      _usedMultiTouch = false;
    }
  }

  // ---------------------------------------------------------------------------
  // Swipe, dismiss, and pan spring-back animations
  // ---------------------------------------------------------------------------

  int evaluateSwipeStep(PointerEvent event) {
    if (event is! PointerUpEvent) return 0;
    final crossed = _swipeDx.abs() >= swipeDragThreshold ||
        (_swipeDx.abs() >= swipeFlingMinDistance && _velocityX.abs() >= swipeFlingMinVelocity);
    if (!crossed) return 0;
    return _swipeDx < 0 ? 1 : -1;
  }

  void springBackSwipe({required bool disableAnimations}) {
    animateSwipeTo(targetDx: 0, disableAnimations: disableAnimations);
  }

  void animateSwipeTo({
    required double targetDx,
    required bool disableAnimations,
    VoidCallback? onComplete,
  }) {
    if (_dragMode == _SingleDragMode.swipeH) _dragMode = _SingleDragMode.none;
    _onSwipeComplete = null;
    if (disableAnimations || (_swipeDx - targetDx).abs() <= 0.5) {
      _swipeAnim.stop();
      _swipeDx = targetDx;
      if (onComplete != null) {
        onComplete();
      } else {
        notifyListeners();
      }
      return;
    }
    _swipeFrom = _swipeDx;
    _swipeTo = targetDx;
    _onSwipeComplete = onComplete;
    _swipeAnim.forward(from: 0);
  }

  void springBackPanIfNeeded({
    required Size viewSize,
    required Size fittedSize,
    required bool disableAnimations,
  }) {
    final target = clampPan(_pan, _scale, viewSize: viewSize, fittedSize: fittedSize);
    if ((_pan - target).distance <= 0.5) {
      if (_pan != target) {
        _pan = target;
        notifyListeners();
      }
      return;
    }
    if (disableAnimations) {
      _panSpringAnim.stop();
      _pan = target;
      notifyListeners();
      return;
    }
    _panSpringFrom = _pan;
    _panSpringTo = target;
    _panSpringAnim.forward(from: 0);
  }

  bool shouldCommitDismiss(PointerEvent event) {
    return event is PointerUpEvent && (_dismissDy >= 80 || (_dismissDy >= 24 && _velocityY >= 400));
  }

  void springBackDismiss({required bool disableAnimations}) {
    if (_dragMode == _SingleDragMode.dismissV) _dragMode = _SingleDragMode.none;
    if (_dismissDy <= 0.1) {
      if (_dismissDy != 0) {
        _dismissDy = 0.0;
        notifyListeners();
      }
      return;
    }
    if (disableAnimations) {
      _dismissDy = 0.0;
      notifyListeners();
      return;
    }
    _dismissResetFrom = _dismissDy;
    _dismissResetAnim.forward(from: 0);
  }

  // ---------------------------------------------------------------------------
  // Scroll zoom, trackpad pan-zoom, and double-tap zoom toggle
  // ---------------------------------------------------------------------------

  void onScrollZoom({
    required double scrollDeltaDy,
    required Offset localFocal,
    required Size viewSize,
    required Size fittedSize,
  }) {
    _zoomAnim.stop();
    _panSpringAnim.stop();
    final nextScale = (_scale * math.exp(-scrollDeltaDy * 0.0016)).clamp(1.0, 6.0);
    final effectiveScale = nextScale <= 1.001 ? 1.0 : nextScale;
    final center = Offset(viewSize.width / 2, viewSize.height / 2);
    final ratio = effectiveScale / _scale;
    final nextPan = effectiveScale <= 1.001
        ? Offset.zero
        : clampPan(
            _pan * ratio + (localFocal - center) * (1 - ratio),
            effectiveScale,
            viewSize: viewSize,
            fittedSize: fittedSize,
          );
    _scale = effectiveScale;
    _pan = nextPan;
    notifyListeners();
  }

  void onTrackpadStart([Duration? timeStamp]) {
    commitPendingSwipeAnimation();
    _zoomAnim.stop();
    _panSpringAnim.stop();
    _panZoomScale = 1.0;
    _trackpadMode = _TrackpadMode.none;
    _trackpadStartPan = _pan;
    _trackpadLastTime = timeStamp;
    _velocityX = 0.0;
    _velocityY = 0.0;
    var changed = false;
    if (_swipeAnim.isAnimating) {
      _swipeAnim.stop();
      _swipeDx = 0.0;
      changed = true;
    }
    if (_dismissResetAnim.isAnimating) {
      _dismissResetAnim.stop();
      _dismissDy = 0.0;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void onTrackpadUpdate({
    required double eventScale,
    required Offset pan,
    required Offset panDelta,
    required Offset localFocal,
    required Size viewSize,
    required Size fittedSize,
    Duration? timeStamp,
    bool canSwipeLeft = true,
    bool canSwipeRight = true,
    bool allowHorizontalSwipe = true,
    bool allowDismiss = false,
  }) {
    if (timeStamp != null && _trackpadLastTime != null) {
      final dtUs = (timeStamp - _trackpadLastTime!).inMicroseconds;
      if (dtUs > 0) {
        final instantVx = panDelta.dx * 1e6 / dtUs;
        final instantVy = panDelta.dy * 1e6 / dtUs;
        _velocityX = _velocityX * 0.5 + instantVx * 0.5;
        _velocityY = _velocityY * 0.5 + instantVy * 0.5;
      }
    }
    if (timeStamp != null) _trackpadLastTime = timeStamp;

    final scaleChanged = eventScale > 0 && (eventScale - 1.0).abs() >= 0.015;
    if (scaleChanged && _trackpadMode != _TrackpadMode.zoomPan) {
      _trackpadMode = _TrackpadMode.zoomPan;
      _swipeDx = 0.0;
      _dismissDy = 0.0;
    }

    final maxX = maxPanX(_scale, viewSize: viewSize, fittedSize: fittedSize);
    final maxY = maxPanY(_scale, viewSize: viewSize, fittedSize: fittedSize);
    final canPanX = maxX > 0.5;
    final canPanY = maxY > 0.5;
    final startedAtLeftEdge = _trackpadStartPan.dx <= -maxX + _edgeEpsilon;
    final startedAtRightEdge = _trackpadStartPan.dx >= maxX - _edgeEpsilon;
    final startedAtTopEdge = _trackpadStartPan.dy >= maxY - _edgeEpsilon;

    if (_trackpadMode == _TrackpadMode.none) {
      if (pan.dx.abs() >= 8 || pan.dy.abs() >= 8) {
        final mostlyHorizontal = pan.dx.abs() > pan.dy.abs();
        final mostlyDownward = pan.dy >= 8 && pan.dy >= pan.dx.abs() * 0.6;
        if (allowHorizontalSwipe && mostlyHorizontal) {
          final pullingNextFromEdge = pan.dx < 0 && (!canPanX || startedAtLeftEdge);
          final pullingPrevFromEdge = pan.dx > 0 && (!canPanX || startedAtRightEdge);
          if (pullingNextFromEdge || pullingPrevFromEdge) {
            _trackpadMode = _TrackpadMode.swipeH;
          } else if (canPanX || canPanY) {
            _trackpadMode = _TrackpadMode.zoomPan;
          }
        } else if (allowDismiss && mostlyDownward && (!canPanY || startedAtTopEdge)) {
          _trackpadMode = _TrackpadMode.dismissV;
        } else if (canPanX || canPanY) {
          _trackpadMode = _TrackpadMode.zoomPan;
        } else if (allowHorizontalSwipe && mostlyHorizontal) {
          _trackpadMode = _TrackpadMode.swipeH;
        } else if (allowDismiss && mostlyDownward) {
          _trackpadMode = _TrackpadMode.dismissV;
        }
      }
    }

    switch (_trackpadMode) {
      case _TrackpadMode.none:
        return;

      case _TrackpadMode.dismissV:
        _dismissDy = math.max(0.0, pan.dy);
        notifyListeners();
        return;

      case _TrackpadMode.swipeH:
        final blocked = (pan.dx < 0 && !canSwipeLeft) || (pan.dx > 0 && !canSwipeRight);
        _swipeDx = blocked ? pan.dx * boundaryDamping : pan.dx;
        notifyListeners();
        return;

      case _TrackpadMode.zoomPan:
        var nextScale = _scale;
        if (eventScale > 0) {
          final factor = eventScale / _panZoomScale;
          _panZoomScale = eventScale;
          if ((factor - 1).abs() >= 0.0008) {
            nextScale = (_scale * factor).clamp(1.0, 6.0);
          }
        }
        final effectiveScale = nextScale <= 1.001 ? 1.0 : nextScale;
        final center = Offset(viewSize.width / 2, viewSize.height / 2);
        final ratio = effectiveScale / _scale;
        final nextPan = _pan * ratio + (localFocal - center) * (1 - ratio) + panDelta;
        _scale = effectiveScale;
        _pan = _dampPan(nextPan, _scale, viewSize: viewSize, fittedSize: fittedSize);
        notifyListeners();
        return;
    }
  }

  void onTrackpadEnd({
    required Size viewSize,
    required Size fittedSize,
    required bool canStepPrev,
    required bool canStepNext,
    required double pageStride,
    required bool disableAnimations,
    required void Function(int step) onCommitStep,
    VoidCallback? onDismiss,
  }) {
    final mode = _trackpadMode;
    _trackpadMode = _TrackpadMode.none;
    _trackpadLastTime = null;
    _panZoomScale = 1.0;

    if (mode == _TrackpadMode.dismissV) {
      if (_dismissDy >= 80 || (_dismissDy >= 24 && _velocityY >= 400)) {
        onDismiss?.call();
      } else {
        springBackDismiss(disableAnimations: disableAnimations);
      }
      return;
    }

    if (mode == _TrackpadMode.swipeH || _swipeDx != 0) {
      final crossed = _swipeDx.abs() >= swipeDragThreshold ||
          (_swipeDx.abs() >= swipeFlingMinDistance && _velocityX.abs() >= swipeFlingMinVelocity);
      final step = !crossed ? 0 : (_swipeDx < 0 ? 1 : -1);
      final canStep = (step < 0 && canStepPrev) || (step > 0 && canStepNext);
      if (canStep) {
        animateSwipeTo(
          targetDx: -step * pageStride,
          disableAnimations: disableAnimations,
          onComplete: () => onCommitStep(step),
        );
      } else {
        springBackSwipe(disableAnimations: disableAnimations);
      }
      return;
    }

    springBackPanIfNeeded(
      viewSize: viewSize,
      fittedSize: fittedSize,
      disableAnimations: disableAnimations,
    );
  }

  /// Resets zoom and pan to `1.0` / `Offset.zero` if currently zoomed or panned;
  /// otherwise zooms in to [doubleTapScale] anchored at [localFocal].
  void toggleDoubleTapZoom({
    required Offset localFocal,
    required Size viewSize,
    required Size fittedSize,
    required bool disableAnimations,
    double doubleTapScale = 2.0,
  }) {
    _zoomAnim.stop();
    _panSpringAnim.stop();
    final double targetScale;
    final Offset targetPan;
    if (!isZoomReset) {
      targetScale = 1.0;
      targetPan = Offset.zero;
    } else {
      targetScale = doubleTapScale.clamp(1.0, 6.0);
      final center = Offset(viewSize.width / 2, viewSize.height / 2);
      final rawPan = (localFocal - center) * (1 - targetScale);
      targetPan = clampPan(rawPan, targetScale, viewSize: viewSize, fittedSize: fittedSize);
    }
    if (disableAnimations) {
      _scale = targetScale;
      _pan = targetPan;
      notifyListeners();
      return;
    }
    _zoomFromScale = _scale;
    _zoomToScale = targetScale;
    _zoomFromPan = _pan;
    _zoomToPan = targetPan;
    _zoomAnim.forward(from: 0);
  }

  @override
  void dispose() {
    _swipeAnim.dispose();
    _panSpringAnim.dispose();
    _dismissResetAnim.dispose();
    _zoomAnim.dispose();
    super.dispose();
  }
}

class _PinchAnchor {
  final double dist;
  final Offset focal;
  final double scale;
  final Offset pan;
  const _PinchAnchor({
    required this.dist,
    required this.focal,
    required this.scale,
    required this.pan,
  });
}
