import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Holds zoom, focal-point pan, and swipe-down dismiss gesture state for an
/// opened photo or video in `BatchPreview`.
class ZoomGestureController extends ChangeNotifier {
  double _scale = 1;
  Offset _pan = Offset.zero;
  _PinchAnchor? _pinch;
  bool _usedMultiTouch = false;
  Offset? _singleDownPos;
  Offset? _lastMovePos;
  Duration? _lastMoveTime;
  bool _dismissing = false;
  double _dismissDy = 0;
  double _dismissVelocityY = 0;
  double _dismissResetFrom = 0;
  bool _swipingHorizontal = false;
  double _swipeDx = 0;
  double _swipeVelocityX = 0;
  double _swipeAnimFrom = 0;
  double _swipeAnimTo = 0;
  VoidCallback? _onSwipeComplete;
  int? _rightPanPointer;
  Offset? _rightPanLast;
  double _panZoomScale = 1;

  late final AnimationController _dismissReset;
  late final AnimationController _swipeReset;

  ZoomGestureController({required TickerProvider vsync}) {
    _dismissReset = AnimationController(vsync: vsync, duration: const Duration(milliseconds: 180))
      ..addListener(() {
        final eased = Curves.easeOutCubic.transform(_dismissReset.value);
        _dismissDy = _dismissResetFrom * (1 - eased);
        notifyListeners();
      });
    _swipeReset = AnimationController(vsync: vsync, duration: const Duration(milliseconds: 220))
      ..addListener(() {
        final eased = Curves.easeOutCubic.transform(_swipeReset.value);
        _swipeDx = _swipeAnimFrom + (_swipeAnimTo - _swipeAnimFrom) * eased;
        notifyListeners();
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          final cb = _onSwipeComplete;
          _onSwipeComplete = null;
          cb?.call();
        }
      });
  }

  double get scale => _scale;
  Offset get pan => _pan;
  double get dismissDy => _dismissDy;
  bool get dismissing => _dismissing;
  double get swipeDx => _swipeDx;
  bool get swipingHorizontal => _swipingHorizontal;
  bool get usedMultiTouch => _usedMultiTouch;
  int? get rightPanPointer => _rightPanPointer;

  double get dismissFade => 1 - (_dismissDy / 360).clamp(0.0, 1.0).toDouble() * 0.7;

  double get dismissScale => (1 - (_dismissDy / 1200)).clamp(0.84, 1.0).toDouble();

  /// Resets transform and all in-progress gesture state (called on open/close).
  void resetAll() {
    _dismissReset.stop();
    _swipeReset.stop();
    _onSwipeComplete = null;
    _scale = 1;
    _pan = Offset.zero;
    _pinch = null;
    _usedMultiTouch = false;
    _singleDownPos = null;
    _lastMovePos = null;
    _lastMoveTime = null;
    _dismissing = false;
    _dismissDy = 0;
    _dismissVelocityY = 0;
    _swipingHorizontal = false;
    _swipeDx = 0;
    _swipeVelocityX = 0;
    _rightPanPointer = null;
    _rightPanLast = null;
    _panZoomScale = 1;
  }

  /// Clears active gesture handles while keeping `_scale`, `_pan`, `_dismissDy`
  /// intact so the close animation can interpolate smoothly back to the card.
  void clearActiveGestures() {
    _rightPanPointer = null;
    _rightPanLast = null;
    _dismissing = false;
    _swipingHorizontal = false;
    _onSwipeComplete = null;
    _pinch = null;
  }

  void startRightPan(int pointer, Offset position) {
    _rightPanPointer = pointer;
    _rightPanLast = position;
  }

  bool updateRightPan({
    required PointerMoveEvent event,
    required bool photoReady,
    required Size viewSize,
    required Size fittedSize,
  }) {
    if (event.pointer != _rightPanPointer) return false;
    final last = _rightPanLast;
    _rightPanLast = event.position;
    if (photoReady && last != null) {
      final delta = event.position - last;
      _pan = clampPan(_pan + delta, _scale, viewSize: viewSize, fittedSize: fittedSize);
      notifyListeners();
    }
    return true;
  }

  bool endRightPan(int pointer) {
    if (pointer != _rightPanPointer) return false;
    _rightPanPointer = null;
    _rightPanLast = null;
    return true;
  }

  void onSinglePrimaryDown(PointerDownEvent event) {
    if (_swipeReset.isAnimating && _onSwipeComplete != null) {
      final pending = _onSwipeComplete;
      _onSwipeComplete = null;
      _swipeReset.stop();
      pending?.call();
    }
    _pinch = null;
    _usedMultiTouch = false;
    _singleDownPos = event.position;
    _lastMovePos = event.position;
    _lastMoveTime = event.timeStamp;
    _dismissing = false;
    _dismissVelocityY = 0;
    _swipingHorizontal = false;
    _swipeVelocityX = 0;
    var changed = false;
    if (_dismissReset.isAnimating) {
      _dismissReset.stop();
      _dismissDy = 0;
      changed = true;
    }
    if (_swipeReset.isAnimating) {
      _swipeReset.stop();
      _swipeDx = 0;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void onMultiTouchDown({
    required bool photoReady,
    required List<Offset> localPoints,
  }) {
    _usedMultiTouch = true;
    _dismissing = false;
    _swipingHorizontal = false;
    _onSwipeComplete = null;
    var changed = false;
    if (_dismissDy != 0) {
      _dismissReset.stop();
      _dismissDy = 0;
      changed = true;
    }
    if (_swipeDx != 0) {
      _swipeReset.stop();
      _swipeDx = 0;
      changed = true;
    }
    if (changed) notifyListeners();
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

  /// Tracks single-finger downward dismiss or horizontal navigation swipe on mobile.
  /// Returns true if the gesture is currently dismissing or swiping horizontally.
  bool updateSingleSwipe(
    PointerMoveEvent event, {
    bool canSwipeLeft = true,
    bool canSwipeRight = true,
  }) {
    if (_usedMultiTouch) return false;
    final start = _singleDownPos;
    if (start == null) return false;
    final lastTime = _lastMoveTime;
    final lastPos = _lastMovePos;
    if (lastTime != null && lastPos != null) {
      final dtUs = (event.timeStamp - lastTime).inMicroseconds;
      if (dtUs > 0) {
        final instantVx = (event.position.dx - lastPos.dx) * 1e6 / dtUs;
        final instantVy = (event.position.dy - lastPos.dy) * 1e6 / dtUs;
        _swipeVelocityX = _swipeVelocityX * 0.5 + instantVx * 0.5;
        _dismissVelocityY = _dismissVelocityY * 0.5 + instantVy * 0.5;
      }
    }
    _lastMovePos = event.position;
    _lastMoveTime = event.timeStamp;
    final total = event.position - start;
    if (!_dismissing && !_swipingHorizontal) {
      if (total.dy >= 8 && total.dy >= total.dx.abs() * 0.6) {
        _dismissing = true;
      } else if (total.dx.abs() >= 8 && total.dx.abs() > total.dy.abs()) {
        _swipingHorizontal = true;
      }
    }
    if (_dismissing) {
      _dismissDy = math.max(0.0, total.dy);
      notifyListeners();
      return true;
    }
    if (_swipingHorizontal) {
      final rawDx = total.dx;
      final blocked = (rawDx < 0 && !canSwipeLeft) || (rawDx > 0 && !canSwipeRight);
      _swipeDx = blocked ? rawDx * 0.35 : rawDx;
      notifyListeners();
      return true;
    }
    return false;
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
      _singleDownPos = null;
      _lastMovePos = null;
      _lastMoveTime = null;
      _usedMultiTouch = false;
    }
  }

  /// Evaluates whether a completed swipe-down crossed the dismiss threshold.
  bool shouldCommitDismiss(PointerEvent event) {
    return event is PointerUpEvent && (_dismissDy >= 80 || (_dismissDy >= 24 && _dismissVelocityY >= 400));
  }

  void finishDismissAttempt({required bool disableAnimations}) {
    _dismissing = false;
    springBackDismiss(disableAnimations: disableAnimations);
  }

  void springBackDismiss({required bool disableAnimations}) {
    if (_dismissDy <= 0.1) {
      if (_dismissDy != 0) {
        _dismissDy = 0;
        notifyListeners();
      }
      return;
    }
    if (disableAnimations) {
      _dismissDy = 0;
      notifyListeners();
      return;
    }
    _dismissResetFrom = _dismissDy;
    _dismissReset.forward(from: 0);
  }

  /// Returns `+1` for next photo (swipe left), `-1` for previous photo (swipe right),
  /// or `0` if the horizontal swipe did not cross the threshold.
  int horizontalSwipeStep(PointerEvent event) {
    if (event is! PointerUpEvent) return 0;
    final crossed = _swipeDx.abs() >= 48 || (_swipeDx.abs() >= 18 && _swipeVelocityX.abs() >= 300);
    if (!crossed) return 0;
    return _swipeDx < 0 ? 1 : -1;
  }

  void finishHorizontalSwipe({required bool disableAnimations}) {
    animateHorizontalSwipe(targetDx: 0, disableAnimations: disableAnimations);
  }

  /// Slides `_swipeDx` smoothly to [targetDx] and invokes [onComplete] once settled.
  void animateHorizontalSwipe({
    required double targetDx,
    required bool disableAnimations,
    VoidCallback? onComplete,
  }) {
    _swipingHorizontal = false;
    _onSwipeComplete = null;
    if (disableAnimations || (_swipeDx - targetDx).abs() <= 0.5) {
      _swipeReset.stop();
      _swipeDx = targetDx;
      if (onComplete != null) {
        onComplete();
      } else {
        notifyListeners();
      }
      return;
    }
    _swipeAnimFrom = _swipeDx;
    _swipeAnimTo = targetDx;
    _onSwipeComplete = onComplete;
    _swipeReset.forward(from: 0);
  }

  void onScrollZoom({
    required double scrollDeltaDy,
    required Offset localFocal,
    required Size viewSize,
    required Size fittedSize,
  }) {
    final nextScale = (_scale * math.exp(-scrollDeltaDy * 0.0016)).clamp(1.0, 6.0);
    final effectiveScale = nextScale <= 1.001 ? 1.0 : nextScale;
    final center = Offset(viewSize.width / 2, viewSize.height / 2);
    final ratio = effectiveScale / _scale;
    final nextPan = effectiveScale <= 1.001
        ? Offset.zero
        : clampPan(_pan * ratio + (localFocal - center) * (1 - ratio), effectiveScale,
            viewSize: viewSize, fittedSize: fittedSize);
    _scale = effectiveScale;
    _pan = nextPan;
    notifyListeners();
  }

  void onTrackpadStart() {
    _panZoomScale = 1;
  }

  void onTrackpadUpdate({
    required double eventScale,
    required Offset panDelta,
    required Offset localFocal,
    required Size viewSize,
    required Size fittedSize,
  }) {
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
    _pan = clampPan(nextPan, _scale, viewSize: viewSize, fittedSize: fittedSize);
    notifyListeners();
  }

  void onTrackpadEnd() {
    _panZoomScale = 1;
  }

  Offset clampPan(Offset pan, double scale, {required Size viewSize, required Size fittedSize}) {
    if (viewSize == Size.zero) return pan;
    final maxX = math.max(0.0, fittedSize.width * scale / 2 + viewSize.width / 2 - 48);
    final maxY = math.max(0.0, fittedSize.height * scale / 2 + viewSize.height / 2 - 48);
    return Offset(pan.dx.clamp(-maxX, maxX), pan.dy.clamp(-maxY, maxY));
  }

  @override
  void dispose() {
    _dismissReset.dispose();
    _swipeReset.dispose();
    super.dispose();
  }
}

class _PinchAnchor {
  final double dist;
  final Offset focal;
  final double scale;
  final Offset pan;
  const _PinchAnchor({required this.dist, required this.focal, required this.scale, required this.pan});
}
