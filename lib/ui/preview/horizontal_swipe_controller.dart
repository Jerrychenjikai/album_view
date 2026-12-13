import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Shared horizontal swipe-to-switch controller extracted from `BatchPreview`
/// and reused across both photo preview and share card preview.
///
/// Tracks horizontal drag offset, velocity EMA, boundary rubber-banding,
/// swipe-commit threshold evaluation, and smooth slide / spring-back animation.
class HorizontalSwipeController extends ChangeNotifier {
  static const double pageGap = 24.0;
  static const double dragThreshold = 48.0;
  static const double flingMinDistance = 18.0;
  static const double flingMinVelocity = 300.0;
  static const double boundaryDamping = 0.35;
  static const Duration animationDuration = Duration(milliseconds: 220);

  bool _swiping = false;
  double _dx = 0;
  double _velocityX = 0;
  double _animFrom = 0;
  double _animTo = 0;
  VoidCallback? _onComplete;
  Offset? _downPos;
  Offset? _lastMovePos;
  Duration? _lastMoveTime;

  late final AnimationController _anim;

  HorizontalSwipeController({required TickerProvider vsync}) {
    _anim = AnimationController(vsync: vsync, duration: animationDuration)
      ..addListener(() {
        final eased = Curves.easeOutCubic.transform(_anim.value);
        _dx = _animFrom + (_animTo - _animFrom) * eased;
        notifyListeners();
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          final cb = _onComplete;
          _onComplete = null;
          cb?.call();
        }
      });
  }

  /// Distance between neighboring page centers for a viewport of [viewportWidth].
  static double pageStrideFor(double viewportWidth) =>
      (viewportWidth <= 0 ? 1.0 : viewportWidth) + pageGap;

  double get dx => _dx;
  bool get swiping => _swiping;
  bool get isAnimating => _anim.isAnimating;

  /// Immediately commits any in-flight page-transition animation so a new
  /// gesture starts cleanly on the destination item.
  void commitPendingAnimation() {
    if (_anim.isAnimating && _onComplete != null) {
      final pending = _onComplete;
      _onComplete = null;
      _anim.stop();
      pending?.call();
    }
  }

  /// Begins tracking a single-pointer horizontal swipe candidate.
  void onPointerDown(PointerDownEvent event) {
    commitPendingAnimation();
    _downPos = event.position;
    _lastMovePos = event.position;
    _lastMoveTime = event.timeStamp;
    _swiping = false;
    _velocityX = 0;
    if (_anim.isAnimating) {
      _anim.stop();
      _dx = 0;
      notifyListeners();
    }
  }

  /// Updates the tracked pointer and returns `true` once horizontal swiping is active.
  bool onPointerMove(
    PointerMoveEvent event, {
    bool canSwipeLeft = true,
    bool canSwipeRight = true,
  }) {
    final start = _downPos;
    if (start == null) return false;
    final lastTime = _lastMoveTime;
    final lastPos = _lastMovePos;
    if (lastTime != null && lastPos != null) {
      final dtUs = (event.timeStamp - lastTime).inMicroseconds;
      if (dtUs > 0) {
        final instantVx = (event.position.dx - lastPos.dx) * 1e6 / dtUs;
        _velocityX = _velocityX * 0.5 + instantVx * 0.5;
      }
    }
    _lastMovePos = event.position;
    _lastMoveTime = event.timeStamp;
    final total = event.position - start;
    if (!_swiping) {
      if (total.dx.abs() >= 8 && total.dx.abs() > total.dy.abs()) {
        _swiping = true;
      }
    }
    if (!_swiping) return false;
    applyDrag(
      rawDx: total.dx,
      velocityX: _velocityX,
      canSwipeLeft: canSwipeLeft,
      canSwipeRight: canSwipeRight,
    );
    return true;
  }

  /// Applies a horizontal drag displacement from an external gesture coordinator
  /// (such as `ZoomGestureController`, which arbitrates vertical vs horizontal axes).
  void applyDrag({
    required double rawDx,
    required double velocityX,
    bool canSwipeLeft = true,
    bool canSwipeRight = true,
  }) {
    _swiping = true;
    _velocityX = velocityX;
    final blocked = (rawDx < 0 && !canSwipeLeft) || (rawDx > 0 && !canSwipeRight);
    _dx = blocked ? rawDx * boundaryDamping : rawDx;
    notifyListeners();
  }

  /// Returns `+1` for next item (swipe left), `-1` for previous item (swipe right),
  /// or `0` if the swipe did not cross the commit threshold.
  int evaluateStep(PointerEvent event) {
    if (event is! PointerUpEvent) return 0;
    final crossed = _dx.abs() >= dragThreshold ||
        (_dx.abs() >= flingMinDistance && _velocityX.abs() >= flingMinVelocity);
    if (!crossed) return 0;
    return _dx < 0 ? 1 : -1;
  }

  /// Evaluates a pointer release and either slides to the neighboring page
  /// (invoking [onCommitStep] when settled) or springs back to center.
  void finishDrag(
    PointerEvent event, {
    required bool canStepPrev,
    required bool canStepNext,
    required double pageStride,
    required bool disableAnimations,
    required void Function(int step) onCommitStep,
  }) {
    _clearPointerTracking();
    final step = evaluateStep(event);
    final canStep = (step < 0 && canStepPrev) || (step > 0 && canStepNext);
    if (canStep) {
      animateTo(
        targetDx: -step * pageStride,
        disableAnimations: disableAnimations,
        onComplete: () => onCommitStep(step),
      );
    } else {
      springBack(disableAnimations: disableAnimations);
    }
  }

  /// Springs the horizontal offset back to `0`.
  void springBack({required bool disableAnimations}) {
    animateTo(targetDx: 0, disableAnimations: disableAnimations);
  }

  /// Slides [dx] smoothly to [targetDx] and invokes [onComplete] once settled.
  void animateTo({
    required double targetDx,
    required bool disableAnimations,
    VoidCallback? onComplete,
  }) {
    _swiping = false;
    _onComplete = null;
    if (disableAnimations || (_dx - targetDx).abs() <= 0.5) {
      _anim.stop();
      _dx = targetDx;
      if (onComplete != null) {
        onComplete();
      } else {
        notifyListeners();
      }
      return;
    }
    _animFrom = _dx;
    _animTo = targetDx;
    _onComplete = onComplete;
    _anim.forward(from: 0);
  }

  /// Cancels any active swipe and snaps [dx] back to `0` immediately.
  void cancel() {
    _swiping = false;
    _onComplete = null;
    _clearPointerTracking();
    if (_dx != 0 || _anim.isAnimating) {
      _anim.stop();
      _dx = 0;
      notifyListeners();
    }
  }

  /// Clears active gesture state without resetting [dx] (e.g. during close animation).
  void clearActiveGesture() {
    _swiping = false;
    _onComplete = null;
    _clearPointerTracking();
  }

  /// Resets all horizontal swipe state silently (called on item switch / open / close).
  void reset() {
    _anim.stop();
    _onComplete = null;
    _swiping = false;
    _dx = 0;
    _velocityX = 0;
    _clearPointerTracking();
  }

  void _clearPointerTracking() {
    _downPos = null;
    _lastMovePos = null;
    _lastMoveTime = null;
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }
}

/// Reusable horizontal swipe deck that lays out the active item alongside
/// preloaded off-screen left/right neighbor items, using [HorizontalSwipeController].
class HorizontalSwipeDeck extends StatefulWidget {
  final int itemCount;
  final int currentIndex;
  final ValueChanged<int> onStep;
  final Widget Function(BuildContext context, int index, {required bool isCurrent}) itemBuilder;
  final HorizontalSwipeController? controller;
  final bool enabled;

  const HorizontalSwipeDeck({
    super.key,
    required this.itemCount,
    required this.currentIndex,
    required this.onStep,
    required this.itemBuilder,
    this.controller,
    this.enabled = true,
  });

  @override
  State<HorizontalSwipeDeck> createState() => _HorizontalSwipeDeckState();
}

class _HorizontalSwipeDeckState extends State<HorizontalSwipeDeck>
    with SingleTickerProviderStateMixin {
  HorizontalSwipeController? _ownedController;
  int? _activePointer;
  double _viewportWidth = 1;

  HorizontalSwipeController get _controller => widget.controller ?? _ownedController!;

  bool get _canStepPrev => widget.currentIndex > 0;
  bool get _canStepNext => widget.currentIndex + 1 < widget.itemCount;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _ownedController = HorizontalSwipeController(vsync: this);
    }
    _controller.addListener(_onSwipeChanged);
  }

  @override
  void didUpdateWidget(HorizontalSwipeDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownedController)?.removeListener(_onSwipeChanged);
      if (widget.controller == null && _ownedController == null) {
        _ownedController = HorizontalSwipeController(vsync: this);
      }
      _controller.addListener(_onSwipeChanged);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onSwipeChanged);
    _ownedController?.dispose();
    super.dispose();
  }

  void _onSwipeChanged() {
    if (mounted) setState(() {});
  }

  void _onPointerDown(PointerDownEvent event) {
    if (!widget.enabled) return;
    if ((event.buttons & kSecondaryMouseButton) != 0) return;
    if (_activePointer != null) return;
    _activePointer = event.pointer;
    _controller.onPointerDown(event);
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!widget.enabled || event.pointer != _activePointer) return;
    _controller.onPointerMove(
      event,
      canSwipeLeft: _canStepNext,
      canSwipeRight: _canStepPrev,
    );
  }

  void _onPointerEnd(PointerEvent event) {
    if (event.pointer != _activePointer) return;
    _activePointer = null;
    if (!widget.enabled) {
      _controller.cancel();
      return;
    }
    if (!_controller.swiping) {
      _controller.clearActiveGesture();
      return;
    }
    final reduce = MediaQuery.disableAnimationsOf(context);
    _controller.finishDrag(
      event,
      canStepPrev: _canStepPrev,
      canStepNext: _canStepNext,
      pageStride: HorizontalSwipeController.pageStrideFor(_viewportWidth),
      disableAnimations: reduce,
      onCommitStep: (step) {
        if (!mounted) return;
        _controller.reset();
        widget.onStep(step);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _viewportWidth = constraints.maxWidth > 0 ? constraints.maxWidth : 1;
        final pageStride = HorizontalSwipeController.pageStrideFor(_viewportWidth);
        final dx = _controller.dx;
        final current = widget.currentIndex;
        final hasPrev = current > 0;
        final hasNext = current + 1 < widget.itemCount;

        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerEnd,
          onPointerCancel: _onPointerEnd,
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasPrev)
                  Transform.translate(
                    offset: Offset(-pageStride + dx, 0),
                    child: IgnorePointer(
                      child: Center(
                        child: widget.itemBuilder(context, current - 1, isCurrent: false),
                      ),
                    ),
                  ),
                if (hasNext)
                  Transform.translate(
                    offset: Offset(pageStride + dx, 0),
                    child: IgnorePointer(
                      child: Center(
                        child: widget.itemBuilder(context, current + 1, isCurrent: false),
                      ),
                    ),
                  ),
                Transform.translate(
                  offset: Offset(dx, 0),
                  child: Center(
                    child: widget.itemBuilder(context, current, isCurrent: true),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
