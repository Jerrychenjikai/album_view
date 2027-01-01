import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../l10n/app_localizations.dart';
import '../models/media_batch.dart';
import '../state/album_controller.dart';
import '../theme/app_theme.dart';
import '../timeline/resolution_flight.dart';
import '../timeline/time_resolution.dart';
import '../timeline/timeline_metrics.dart';
import 'batch_stack.dart';

class TimelineBoard extends StatefulWidget {
  final AlbumController controller;
  final double trackHeight;
  final double viewWidth;
  final List<MediaBatch> batches;
  final bool shareArmed;
  final void Function(MediaBatch batch, Offset? origin)? onShareBatch;

  const TimelineBoard({
    super.key,
    required this.controller,
    required this.trackHeight,
    required this.viewWidth,
    required this.batches,
    this.shareArmed = false,
    this.onShareBatch,
  });

  @override
  State<TimelineBoard> createState() => _TimelineBoardState();
}

class _TimelineBoardState extends State<TimelineBoard> with TickerProviderStateMixin {
  static const double _coverSwipeThreshold = 28.0;

  final Map<int, Offset> _pointers = {};
  double _travel = 0;
  bool _dragged = false;
  Offset? _downPos;
  int _dragAxis = 0; // 0 = undecided, 1 = horizontal pan, 2 = vertical cover swipe
  String? _verticalBatchId;
  double _verticalDragDy = 0;
  int? _rightPointer;
  Offset? _rightDownPos;
  String? _rightBatchId;
  int _trackpadAxis = 0;
  String? _trackpadBatchId;
  double? _pinchStartDistance;
  double? _pinchStartPpd;
  double? _pinchFocalDay;
  double _panZoomScale = 1;

  late final AnimationController _coverAnim;
  String? _cyclingBatchId;
  MediaBatch? _cyclingBatch;
  int _cycleDirection = -1;
  double _cycleStartDy = 0;

  late final AnimationController _flightClock;
  ResolutionFlight? _flight;
  bool _hasPrev = false;
  int _prevSig = 0;
  List<MediaBatch>? _prevBatches;
  double _prevPpd = 1;
  double _prevResolutionDays = 1;
  double _poseT = 0;
  bool _zoomHold = false;
  List<MediaBatch>? _heldBatches;
  double _heldPpd = 1;
  double _heldDays = 1;
  bool _wasLoading = false;

  @override
  void initState() {
    super.initState();
    _flightClock = AnimationController(vsync: this)
      ..addListener(() {
        _poseT = _flightClock.value;
        if (mounted) setState(() {});
      })
      ..addStatusListener(_onFlightStatus);
    _coverAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 340))
      ..addListener(() {
        if (mounted) setState(() {});
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _commitInFlightCoverCycle();
        }
      });
  }

  @override
  void dispose() {
    _coverAnim.dispose();
    _flightClock.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(TimelineBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sig = _signature(widget.batches);
    final ppd = widget.controller.viewport.pixelsPerDay;
    final days = widget.controller.resolutionFor(widget.trackHeight).days;
    final loading = widget.controller.loading;
    final zooming = widget.controller.zooming;

    if (!_hasPrev) {
      _remember(sig, ppd, days);
      _wasLoading = loading;
      return;
    }

    // While the scale is still moving, keep the groupings from when the
    // gesture started. One flight runs after the wheel, pinch, or buttons stop.
    if (zooming) {
      if (!_zoomHold) {
        _zoomHold = true;
        _heldBatches = _prevBatches ?? oldWidget.batches;
        _heldPpd = _prevPpd;
        _heldDays = _prevResolutionDays;
        _flight = null;
        _flightClock.stop();
      }
      _wasLoading = loading;
      return;
    }

    if (_zoomHold) {
      _finishZoomHold(sig, ppd, days, loading);
      _wasLoading = loading;
      return;
    }

    if (sig != _prevSig) {
      final reduce = MediaQuery.disableAnimationsOf(context);
      final previous = _prevBatches;
      final resolutionChanged = (days - _prevResolutionDays).abs() > 1e-6;
      final blockedByLoading = (loading || _wasLoading) && !resolutionChanged;
      final cannotAnimate = reduce || previous == null || previous.isEmpty || widget.batches.isEmpty;
      if (!blockedByLoading && !cannotAnimate) {
        final from = _flight == null ? previous : _visualBatches(ppd);
        final fromPpd = _flight == null ? _prevPpd : ppd;
        _begin(planResolutionFlight(
          from: from,
          fromPpd: fromPpd,
          to: widget.batches,
          toPpd: ppd,
          coarser: days > _prevResolutionDays + 1e-6,
        ));
      } else if (cannotAnimate) {
        _flight = null;
        _flightClock.stop();
      }
    }
    _remember(sig, ppd, days);
    _wasLoading = loading;
  }

  void _finishZoomHold(int sig, double ppd, double days, bool loading) {
    final from = _heldBatches;
    final fromPpd = _heldPpd;
    final fromDays = _heldDays;
    _zoomHold = false;
    _heldBatches = null;
    final to = widget.batches;
    _remember(sig, ppd, days);
    final reduce = MediaQuery.disableAnimationsOf(context);
    final resolutionChanged = (days - fromDays).abs() > 1e-6;
    final blockedByLoading = (loading || _wasLoading) && !resolutionChanged;
    if (blockedByLoading || reduce || from == null || from.isEmpty || to.isEmpty || _signature(from) == sig) {
      _flight = null;
      _flightClock.stop();
      return;
    }
    _begin(planResolutionFlight(
      from: from,
      fromPpd: fromPpd,
      to: to,
      toPpd: ppd,
      coarser: days > fromDays + 1e-6,
    ));
  }

  void _remember(int sig, double ppd, double days) {
    _hasPrev = true;
    _prevSig = sig;
    _prevBatches = widget.batches;
    _prevPpd = ppd;
    _prevResolutionDays = days;
  }

  int _signature(List<MediaBatch> batches) {
    var hash = batches.length;
    for (final batch in batches) {
      hash = 0x1fffffff & ((hash * 33) ^ batch.id.hashCode);
    }
    return hash;
  }

  void _begin(ResolutionFlight flight) {
    _flight = flight;
    _poseT = 0;
    _flightClock.stop();
    _flightClock.duration = Duration(milliseconds: flight.outMs);
    _flightClock.forward(from: 0);
  }

  void _onFlightStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || _flight == null) return;
    setState(() => _flight = null);
  }

  List<MediaBatch> _visualBatches(double ppd) {
    final flight = _flight;
    if (flight == null) return _prevBatches ?? widget.batches;
    final cards = flight.merge && _poseT < 0.78 ? flight.outCards : flight.inCards;
    return [
      for (final card in cards)
        card.batch.copyWith(
          position: Offset(
            poseOf(card, _poseT).days * ppd,
            poseOf(card, _poseT).y,
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final scroll = widget.controller.viewport.scrollX;
    final ppd = widget.controller.viewport.pixelsPerDay;
    final resolution = widget.controller.resolutionFor(widget.trackHeight);
    final held = _zoomHold ? _heldBatches : null;
    final source = held ?? widget.batches;
    final xScale = held == null || _heldPpd <= 0 ? 1.0 : ppd / _heldPpd;
    final visible = <MediaBatch>[];
    final margin = TimelineMetrics.footprintWidth;
    for (final batch in source) {
      final x = batch.position.dx * xScale;
      final screen = x - scroll;
      if (screen < -margin || screen > widget.viewWidth + margin) continue;
      visible.add(xScale == 1 ? batch : batch.copyWith(position: Offset(x, batch.position.dy)));
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.controller.frameIfNeeded(widget.viewWidth, widget.trackHeight);
      widget.controller.ensureScale(widget.viewWidth);
      widget.controller.pumpThumbnails(visible);
    });

    final visualW = TimelineMetrics.cardWidth + TimelineMetrics.fan * 2;
    final visualH = TimelineMetrics.cardHeight + TimelineMetrics.fan;
    final flight = _flight;
    final under = flight?.inCards ?? const <FlightCard>[];
    final over = flight?.outCards ?? const <FlightCard>[];

    return MouseRegion(
      cursor: _pointers.isEmpty ? SystemMouseCursors.grab : SystemMouseCursors.grabbing,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: _onPointerUp,
        onPointerCancel: _onPointerUp,
        onPointerSignal: _onSignal,
        onPointerPanZoomStart: _onPanZoomStart,
        onPointerPanZoomUpdate: _onPanZoomUpdate,
        onPointerPanZoomEnd: _onPanZoomEnd,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _DeskPainter(
                  scrollX: scroll,
                  pixelsPerDay: ppd,
                  rulerHeight: TimelineMetrics.rulerHeight,
                  locale: Localizations.localeOf(context),
                  todayLabel: AppLocalizations.of(context).today,
                ),
              ),
            ),
            if (flight == null)
              for (final batch in visible)
                _placedBatch(
                  key: ValueKey(batch.id),
                  batch: batch,
                  left: batch.position.dx - scroll - visualW / 2,
                  top: TimelineMetrics.rulerHeight + batch.position.dy - visualH / 2,
                  width: visualW,
                  height: visualH,
                  opacity: 1,
                  scale: 1,
                  onTap: () => _handleTap(batch),
                  resolution: resolution,
                )
            else ...[
              for (final card in under)
                if (_flightOnScreen(card, scroll, ppd, widget.viewWidth))
                  _placedBatch(
                    key: ValueKey(card.batch.id),
                    batch: card.batch,
                    left: poseOf(card, _poseT).days * ppd - scroll - visualW / 2,
                    top: TimelineMetrics.rulerHeight + poseOf(card, _poseT).y - visualH / 2,
                    width: visualW,
                    height: visualH,
                    opacity: poseOf(card, _poseT).opacity,
                    scale: poseOf(card, _poseT).scale,
                    onTap: () {},
                    resolution: resolution,
                  ),
              for (final card in over)
                if (_flightOnScreen(card, scroll, ppd, widget.viewWidth))
                  _placedBatch(
                    key: ValueKey(card.key),
                    batch: card.batch,
                    left: poseOf(card, _poseT).days * ppd - scroll - visualW / 2,
                    top: TimelineMetrics.rulerHeight + poseOf(card, _poseT).y - visualH / 2,
                    width: visualW,
                    height: visualH,
                    opacity: poseOf(card, _poseT).opacity,
                    scale: poseOf(card, _poseT).scale,
                    onTap: () {},
                    resolution: resolution,
                  ),
            ],
            if (!widget.controller.loading && widget.batches.isEmpty)
              Positioned.fill(
                child: SafeArea(
                  top: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
                      child: Text(
                        _emptyCopy(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: DeskColors.muted, fontSize: 13, height: 1.45),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _emptyCopy() {
    final l10n = AppLocalizations.of(context);
    final place = widget.controller.sourceLabel;
    if (place == '系统相册') {
      return l10n.emptySystemAlbum;
    }
    if (defaultTargetPlatform == TargetPlatform.macOS && place.isEmpty) {
      return l10n.emptyMacNoFolder;
    }
    if (place.isEmpty) return l10n.emptyNoPhotos;
    return l10n.emptyFolderPlace(widget.controller.localizedSourceLabel(l10n));
  }

  Widget _placedBatch({
    required Key key,
    required MediaBatch batch,
    required double left,
    required double top,
    required double width,
    required double height,
    required double opacity,
    required double scale,
    required VoidCallback onTap,
    required TimeResolution resolution,
  }) {
    final shown = opacity.clamp(0.0, 1.0).toDouble();
    return Positioned(
      key: key,
      left: left,
      top: top,
      width: width,
      height: height,
      child: IgnorePointer(
        ignoring: shown < 0.05,
        child: Opacity(
          opacity: shown,
          child: Transform.scale(
            scale: scale,
            child: BatchStack(
              batch: batch,
              onTap: onTap,
              resolution: resolution,
              dragDy: _verticalBatchId == batch.id && _cyclingBatchId != batch.id ? _verticalDragDy : 0,
              cycleProgress: _cyclingBatchId == batch.id ? _coverAnim.value : null,
              cycleDirection: _cycleDirection,
              cycleStartDy: _cycleStartDy,
            ),
          ),
        ),
      ),
    );
  }

  bool _flightOnScreen(FlightCard card, double scroll, double ppd, double width) {
    final pose = poseOf(card, _poseT);
    final screen = pose.days * ppd - scroll;
    final margin = TimelineMetrics.footprintWidth * 1.6;
    if (screen < -margin || screen > width + margin) return false;
    return true;
  }

  void _handleTap(MediaBatch batch) {
    if (_dragged || _flight != null || _zoomHold || widget.controller.zooming) return;
    final box = context.findRenderObject() as RenderBox?;
    Offset? origin;
    if (box != null && box.hasSize) {
      origin = box.localToGlobal(Offset(
        batch.position.dx - widget.controller.viewport.scrollX,
        TimelineMetrics.rulerHeight + batch.position.dy,
      ));
    }
    if (widget.shareArmed) {
      widget.onShareBatch?.call(batch, origin);
      return;
    }
    widget.controller.openBatch(batch, origin: origin);
  }

  MediaBatch? _hitBatch(Offset localPos) {
    if (_flight != null || _zoomHold || widget.controller.zooming) return null;
    final scroll = widget.controller.viewport.scrollX;
    final visualW = TimelineMetrics.cardWidth + TimelineMetrics.fan * 2;
    final visualH = TimelineMetrics.cardHeight + TimelineMetrics.fan;
    for (final batch in widget.batches.reversed) {
      if (batch.items.length < 2) continue;
      final rect = Rect.fromLTWH(
        batch.position.dx - scroll - visualW / 2,
        TimelineMetrics.rulerHeight + batch.position.dy - visualH / 2,
        visualW,
        visualH,
      );
      if (rect.contains(localPos)) return batch;
    }
    return null;
  }

  MediaBatch? _batchById(String? id) {
    if (id == null) return null;
    for (final batch in widget.batches) {
      if (batch.id == id) return batch;
    }
    return null;
  }

  void _commitInFlightCoverCycle() {
    final batch = _cyclingBatch;
    _cyclingBatch = null;
    _cyclingBatchId = null;
    _coverAnim.stop();
    if (batch != null && mounted) {
      final latest = _batchById(batch.id) ?? batch;
      widget.controller.cycleBatchCover(latest);
    }
  }

  void _triggerCoverCycle(String? batchId, {required int direction, required double startDy}) {
    _commitInFlightCoverCycle();
    final batch = _batchById(batchId);
    if (batch == null || batch.items.length < 2) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      widget.controller.cycleBatchCover(batch);
      return;
    }
    _cyclingBatchId = batch.id;
    _cyclingBatch = batch;
    _cycleDirection = direction;
    _cycleStartDy = startDy;
    _coverAnim.forward(from: 0);
  }

  void _onPointerDown(PointerDownEvent event) {
    if ((event.buttons & kSecondaryMouseButton) != 0) {
      final hit = _hitBatch(event.localPosition);
      if (hit != null) {
        _rightPointer = event.pointer;
        _rightDownPos = event.localPosition;
        _rightBatchId = hit.id;
        _verticalBatchId = hit.id;
        _verticalDragDy = 0;
      }
      return;
    }
    _pointers[event.pointer] = event.localPosition;
    if (_pointers.length == 1) {
      _dragged = false;
      _travel = 0;
      _downPos = event.localPosition;
      _dragAxis = 0;
      _verticalDragDy = 0;
      _verticalBatchId =
          event.kind == PointerDeviceKind.touch ? _hitBatch(event.localPosition)?.id : null;
    }
    if (_pointers.length == 2) {
      _dragAxis = 1;
      _verticalBatchId = null;
      _verticalDragDy = 0;
      _beginPinch();
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer == _rightPointer) {
      final start = _rightDownPos;
      if (start == null) return;
      final total = event.localPosition - start;
      if (total.dy.abs() >= 8 && total.dy.abs() > total.dx.abs()) {
        setState(() {
          _verticalBatchId = _rightBatchId;
          _verticalDragDy = total.dy;
        });
      }
      return;
    }
    final previous = _pointers[event.pointer];
    if (previous == null) return;
    _pointers[event.pointer] = event.localPosition;
    if (_pointers.length >= 2) {
      _updatePinch();
      _dragged = true;
      return;
    }
    final delta = event.localPosition - previous;
    _travel += delta.distance;
    if (!_dragged && _travel < 8) return;
    if (_dragAxis == 0 && _downPos != null) {
      final total = event.localPosition - _downPos!;
      if (_verticalBatchId != null && total.dy.abs() > total.dx.abs() * 1.1) {
        _dragAxis = 2;
      } else {
        _dragAxis = 1;
      }
    }
    _dragged = true;
    if (_dragAxis == 2) {
      final total = event.localPosition - _downPos!;
      setState(() => _verticalDragDy = total.dy);
      return;
    }
    widget.controller.panBy(delta.dx, viewWidth: widget.viewWidth);
  }

  void _onPointerUp(PointerEvent event) {
    if (event.pointer == _rightPointer) {
      final batchId = _rightBatchId;
      final dy = _verticalDragDy;
      _rightPointer = null;
      _rightDownPos = null;
      _rightBatchId = null;
      _verticalBatchId = null;
      _verticalDragDy = 0;
      if (event is PointerUpEvent && dy.abs() >= _coverSwipeThreshold) {
        _triggerCoverCycle(batchId, direction: dy < 0 ? -1 : 1, startDy: dy);
      } else if (dy != 0) {
        setState(() {});
      }
      return;
    }
    final wasPinch = _pinchStartDistance != null || _pointers.length >= 2;
    final wasVertical = _dragAxis == 2;
    final batchId = _verticalBatchId;
    final dy = _verticalDragDy;
    _pointers.remove(event.pointer);
    if (_pointers.isEmpty) {
      _downPos = null;
      _dragAxis = 0;
      _verticalBatchId = null;
      _verticalDragDy = 0;
    }
    _pinchStartDistance = null;
    _pinchStartPpd = null;
    _pinchFocalDay = null;
    if (wasPinch) {
      widget.controller.endZoomGesture();
    } else if (wasVertical) {
      if (event is PointerUpEvent && dy.abs() >= _coverSwipeThreshold) {
        _triggerCoverCycle(batchId, direction: dy < 0 ? -1 : 1, startDy: dy);
      } else if (dy != 0) {
        setState(() {});
      }
    }
  }

  void _beginPinch() {
    final points = _pointers.values.toList();
    if (points.length < 2) return;
    final mid = Offset((points[0].dx + points[1].dx) / 2, (points[0].dy + points[1].dy) / 2);
    final distance = (points[0] - points[1]).distance;
    _pinchStartDistance = distance < 12 ? 12 : distance;
    _pinchStartPpd = widget.controller.viewport.pixelsPerDay;
    _pinchFocalDay = (widget.controller.viewport.scrollX + mid.dx) / widget.controller.viewport.pixelsPerDay;
  }

  void _updatePinch() {
    final points = _pointers.values.toList();
    if (points.length < 2 || _pinchStartDistance == null || _pinchFocalDay == null || _pinchStartPpd == null) {
      return;
    }
    final mid = Offset((points[0].dx + points[1].dx) / 2, (points[0].dy + points[1].dy) / 2);
    final distance = math.max(12.0, (points[0] - points[1]).distance);
    final next = _pinchStartPpd! * distance / _pinchStartDistance!;
    widget.controller.applyViewport(
      pixelsPerDay: next,
      focalDays: _pinchFocalDay!,
      focalScreenX: mid.dx,
      viewWidth: widget.viewWidth,
    );
  }

  void _onPanZoomEnd(PointerPanZoomEndEvent event) {
    _panZoomScale = 1;
    final wasVertical = _trackpadAxis == 2;
    final batchId = _trackpadBatchId;
    final dy = _verticalDragDy;
    _trackpadAxis = 0;
    _trackpadBatchId = null;
    if (wasVertical) {
      _verticalBatchId = null;
      _verticalDragDy = 0;
      if (dy.abs() >= _coverSwipeThreshold) {
        _triggerCoverCycle(batchId, direction: dy < 0 ? -1 : 1, startDy: dy);
      } else if (dy != 0) {
        setState(() {});
      }
      return;
    }
    widget.controller.endZoomGesture();
  }

  void _onSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final dy = event.scrollDelta.dy;
    if (dy == 0) return;
    widget.controller.zoomAt(
      focalScreenX: event.localPosition.dx,
      factor: math.exp(-dy * 0.0016),
      viewWidth: widget.viewWidth,
    );
  }

  void _onPanZoomStart(PointerPanZoomStartEvent event) {
    _panZoomScale = 1;
    _trackpadAxis = 0;
    _trackpadBatchId = _hitBatch(event.localPosition)?.id;
  }

  void _onPanZoomUpdate(PointerPanZoomUpdateEvent event) {
    final scaling = event.scale > 0 && (event.scale - 1.0).abs() >= 0.015;
    if (scaling && _trackpadAxis != 1) {
      _trackpadAxis = 1;
      if (_verticalBatchId != null) {
        setState(() {
          _verticalBatchId = null;
          _verticalDragDy = 0;
        });
      }
    }
    if (_trackpadAxis == 0 && (event.pan.dx.abs() >= 8 || event.pan.dy.abs() >= 8)) {
      if (_trackpadBatchId != null && event.pan.dy.abs() > event.pan.dx.abs() * 1.1) {
        _trackpadAxis = 2;
        _dragged = true;
      } else {
        _trackpadAxis = 1;
      }
    }
    if (_trackpadAxis == 2) {
      setState(() {
        _verticalBatchId = _trackpadBatchId;
        _verticalDragDy = event.pan.dy;
      });
      return;
    }
    if (event.panDelta.dx != 0) {
      widget.controller.panBy(event.panDelta.dx, viewWidth: widget.viewWidth);
      _dragged = true;
    }
    if (event.scale <= 0) return;
    final factor = event.scale / _panZoomScale;
    _panZoomScale = event.scale;
    if ((factor - 1).abs() < 0.0008) return;
    widget.controller.zoomAt(
      focalScreenX: event.localPosition.dx,
      factor: factor,
      viewWidth: widget.viewWidth,
    );
    _dragged = true;
  }
}

class _DeskPainter extends CustomPainter {
  final double scrollX;
  final double pixelsPerDay;
  final double rulerHeight;
  final Locale locale;
  final String todayLabel;

  const _DeskPainter({
    required this.scrollX,
    required this.pixelsPerDay,
    required this.rulerHeight,
    required this.locale,
    required this.todayLabel,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = DeskColors.bg);
    final ppd = pixelsPerDay <= 0 ? 1.0 : pixelsPerDay;
    final start = scrollX / ppd;
    final end = (scrollX + size.width) / ppd;
    final geometry = rulerFor(pixelsPerDay: ppd, startDays: start - 1, endDays: end + 1, locale: locale);

    final shade = Paint()..color = const Color(0x10F3EFE4);
    for (final band in geometry.bands) {
      final x = band.startDays * ppd - scrollX;
      final width = band.spanDays * ppd;
      if (width < 1) continue;
      canvas.drawRect(Rect.fromLTWH(x, rulerHeight, width, size.height - rulerHeight), shade);
    }

    final grid = Paint()
      ..color = const Color(0x223A332C)
      ..strokeWidth = 1;
    for (final tick in geometry.ticks) {
      if (!tick.major && tick.label.isEmpty) continue;
      final x = tick.days * ppd - scrollX;
      if (x < -40 || x > size.width + 40) continue;
      canvas.drawLine(Offset(x, rulerHeight), Offset(x, size.height), grid);
    }

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, rulerHeight), Paint()..color = const Color(0xF21A1612));
    canvas.drawLine(
      Offset(0, rulerHeight - 0.5),
      Offset(size.width, rulerHeight - 0.5),
      Paint()..color = DeskColors.line,
    );

    for (final tick in geometry.ticks) {
      final x = tick.days * ppd - scrollX;
      if (x < -80 || x > size.width + 20) continue;
      canvas.drawLine(
        Offset(x, rulerHeight - (tick.major ? 16 : 8)),
        Offset(x, rulerHeight),
        Paint()
          ..color = tick.major ? DeskColors.amber : DeskColors.line
          ..strokeWidth = tick.major ? 1.4 : 1,
      );
      if (tick.label.isEmpty) continue;
      final painter = TextPainter(
        text: TextSpan(
          text: tick.label,
          style: TextStyle(
            color: tick.major ? DeskColors.paper : DeskColors.muted,
            fontSize: tick.major ? 12 : 11,
            fontWeight: tick.major ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 140);
      painter.paint(canvas, Offset(x + 6, tick.major ? 8 : 18));
      painter.dispose();
    }

    final todayX = timeDays(DateTime.now()) * ppd - scrollX;
    if (todayX >= -20 && todayX <= size.width + 20) {
      canvas.drawLine(
        Offset(todayX, rulerHeight),
        Offset(todayX, size.height),
        Paint()
          ..color = DeskColors.amber.withOpacity(0.85)
          ..strokeWidth = 1.2,
      );
      final tag = TextPainter(
        text: TextSpan(
          text: todayLabel,
          style: const TextStyle(color: DeskColors.ink, fontSize: 11, fontWeight: FontWeight.w700),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(todayX - tag.width / 2 - 6, 6, tag.width + 12, 18),
        const Radius.circular(9),
      );
      canvas.drawRRect(rect, Paint()..color = DeskColors.amber);
      tag.paint(canvas, Offset(todayX - tag.width / 2, 8));
      tag.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant _DeskPainter oldDelegate) {
    return oldDelegate.scrollX != scrollX ||
        oldDelegate.pixelsPerDay != pixelsPerDay ||
        oldDelegate.rulerHeight != rulerHeight ||
        oldDelegate.locale != locale ||
        oldDelegate.todayLabel != todayLabel;
  }
}
