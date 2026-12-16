part of 'preview_gesture_controller.dart';

/// Desktop scroll-wheel zoom, trackpad two-finger gesture arbitration
/// (zoom/pan, horizontal swipe, swipe-down dismiss), and double-tap zoom toggle
/// for [PreviewGestureController].
extension PreviewGestureDesktopControls on PreviewGestureController {
  void onScrollZoom({
    required double scrollDeltaDy,
    required Offset localFocal,
    required Size viewSize,
    required Size fittedSize,
  }) {
    clearTapTracking();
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
    _notify();
  }

  void onTrackpadStart([Duration? timeStamp]) {
    clearTapTracking();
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
    if (changed) _notify();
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

    final maxX = PreviewGestureController.maxPanX(_scale, viewSize: viewSize, fittedSize: fittedSize);
    final maxY = PreviewGestureController.maxPanY(_scale, viewSize: viewSize, fittedSize: fittedSize);
    final canPanX = maxX > 0.5;
    final canPanY = maxY > 0.5;
    final startedAtLeftEdge = _trackpadStartPan.dx <= -maxX + PreviewGestureController._edgeEpsilon;
    final startedAtRightEdge = _trackpadStartPan.dx >= maxX - PreviewGestureController._edgeEpsilon;
    final startedAtTopEdge = _trackpadStartPan.dy >= maxY - PreviewGestureController._edgeEpsilon;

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
        _notify();
        return;

      case _TrackpadMode.swipeH:
        final blocked = (pan.dx < 0 && !canSwipeLeft) || (pan.dx > 0 && !canSwipeRight);
        _swipeDx = blocked ? pan.dx * PreviewGestureController.boundaryDamping : pan.dx;
        _notify();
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
        _notify();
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
      final crossed = _swipeDx.abs() >= PreviewGestureController.swipeDragThreshold ||
          (_swipeDx.abs() >= PreviewGestureController.swipeFlingMinDistance &&
              _velocityX.abs() >= PreviewGestureController.swipeFlingMinVelocity);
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
      _notify();
      return;
    }
    _zoomFromScale = _scale;
    _zoomToScale = targetScale;
    _zoomFromPan = _pan;
    _zoomToPan = targetPan;
    _zoomAnim.forward(from: 0);
  }
}
