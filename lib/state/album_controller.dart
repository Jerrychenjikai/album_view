import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../loaders/image_loader.dart';
import '../models/media_asset.dart';
import '../models/media_batch.dart';
import '../models/media_filter.dart';
import '../timeline/day_timeline_layout.dart';
import '../timeline/time_resolution.dart';
import '../timeline/timeline_metrics.dart';
import '../timeline/timeline_viewport.dart';

enum QuickRange { all, days7, days30, thisYear }

enum IntroPhase { reveal, glide, done }

/// Holds the library, the open time filter, and the infinite-canvas camera.
class AlbumController extends ChangeNotifier {
  AlbumController(this.loader);

  final ImageLoader loader;

  List<MediaAsset> master = const [];
  QuickRange quickRange = QuickRange.all;
  /// `0` imports the whole library. Only the phone loaders honor this.
  int importYears = 0;
  MediaKind? kind;
  final Map<String, int> topIndex = {};
  int coverRevision = 0;
  String? selectedBatchId;
  List<String>? previewIds;
  final TimelineViewport viewport = TimelineViewport();

  bool loading = false;
  /// True from the first wheel / pinch / +/- until the gesture has been quiet.
  bool zooming = false;
  IntroPhase introPhase = IntroPhase.reveal;
  bool pendingGlide = false;
  bool _userMoved = false;
  int scanDone = 0;
  int scanTotal = 0;
  bool scanCounting = false;
  String? error;
  Object? rawError;
  String sourceLabel = '';
  double viewWidth = 0;
  double trackExtent = 0;
  Timer? _glide;
  Timer? _zoomIdle;
  final List<MediaAsset> _scanBuffer = [];

  final Set<String> _thumbInFlight = {};
  final Set<String> _thumbGaveUp = {};
  final List<MediaAsset> _thumbQueue = [];
  int _thumbWorkers = 0;
  int _loadTicket = 0;
  bool _importYearsReady = false;
  DateTime _lastProgressNote = DateTime.fromMillisecondsSinceEpoch(0);

  /// Phone libraries can ask MediaStore / Photos for a date range.
  /// Desktop has to read each file before it knows the capture time.
  bool get limitsImportByDate => !loader.canConfigureFolder;

  /// Batches stay closed until the folder walk finishes.
  bool get canOpenBatches => !loading;

  String? localizedError(AppLocalizations l10n) {
    final raw = rawError;
    if (raw is LibraryException) return raw.localized(l10n);
    return error;
  }

  String localizedSourceLabel(AppLocalizations l10n) {
    if (sourceLabel == '系统相册') return l10n.systemAlbum;
    if (sourceLabel.endsWith('（默认）')) {
      return '${sourceLabel.substring(0, sourceLabel.length - 4)}${l10n.defaultSourceSuffix}';
    }
    return sourceLabel;
  }

  String localizedScanLabel(AppLocalizations l10n) {
    if (!loading) return '';
    final source = localizedSourceLabel(l10n);
    final place = source.isEmpty ? '' : ' · $source';
    if (scanCounting) {
      final head = scanDone <= 0 ? l10n.scanCountingStart : l10n.scanCountingFiles(scanDone);
      return '$head$place';
    }
    if (scanTotal <= 0) {
      final head = scanDone <= 0 ? l10n.scanLoadingStart : l10n.scanLoadingFound(scanDone);
      return '$head$place';
    }
    return l10n.scanLoadingProgress(scanDone, scanTotal);
  }

  String get scanLabel {
    if (!loading) return '';
    final place = sourceLabel.isEmpty ? '' : ' · $sourceLabel';
    if (scanCounting) {
      final head = scanDone <= 0 ? '正在清点文件夹' : '正在清点 · 已看到 $scanDone 个文件';
      return '$head$place';
    }
    if (scanTotal <= 0) {
      final head = scanDone <= 0 ? '正在读取' : '正在读取 · 已找到 $scanDone';
      return '$head$place';
    }
    return '正在读取 $scanDone/$scanTotal · 读完后可以点开';
  }

  /// Null while the total is still unknown, so the bar stays indeterminate.
  double? get scanFraction {
    if (!loading || scanCounting || scanTotal <= 0) return null;
    return (scanDone / scanTotal).clamp(0.0, 1.0);
  }

  MediaFilter get filter {
    final now = DateTime.now();
    DateTime? start;
    switch (quickRange) {
      case QuickRange.all:
        start = null;
      case QuickRange.days7:
        start = now.subtract(const Duration(days: 7));
      case QuickRange.days30:
        start = now.subtract(const Duration(days: 30));
      case QuickRange.thisYear:
        start = DateTime(now.year, 1, 1);
    }
    return MediaFilter(
      startInclusive: start,
      kinds: kind == null ? null : {kind!},
    );
  }

  List<MediaAsset> get visible {
    final current = filter;
    return master.where(current.accepts).toList(growable: false);
  }

  List<MediaBatch> layout(double trackCrossExtent) {
    return DayTimelineLayout.arrange(
      assets: visible,
      trackCrossExtent: trackCrossExtent,
      pixelsPerDay: viewport.pixelsPerDay,
      topIndex: topIndex,
    );
  }

  Future<void> reload({bool refresh = false}) async {
    final ticket = ++_loadTicket;
    final importFilter = await _importFilter();
    _glide?.cancel();
    _glide = null;
    loading = true;
    introPhase = IntroPhase.reveal;
    pendingGlide = false;
    _userMoved = false;
    scanDone = 0;
    scanTotal = 0;
    scanCounting = true;
    error = null;
    rawError = null;
    master = const [];
    _scanBuffer.clear();
    _zoomIdle?.cancel();
    zooming = false;
    _thumbGaveUp.clear();
    _thumbQueue.clear();
    _thumbInFlight.clear();
    _parkOnToday(force: true);
    notifyListeners();
    try {
      try {
        sourceLabel = await loader.describeSource();
        if (ticket == _loadTicket) notifyListeners();
      } catch (_) {}
      final assets = await loader.load(
        filter: importFilter,
        refresh: refresh,
        onBatch: (batch) {
          if (ticket != _loadTicket || batch.isEmpty) return;
          _scanBuffer.addAll(batch);
          if (_scanBuffer.length < 100) return;
          _publishScan(ticket);
        },
        onProgress: (progress) {
          if (ticket != _loadTicket) return;
          scanDone = progress.done;
          scanTotal = progress.total;
          scanCounting = progress.counting;
          final now = DateTime.now();
          final last = progress.total > 0 && progress.done >= progress.total;
          if (!last && now.difference(_lastProgressNote).inMilliseconds < 120) return;
          _lastProgressNote = now;
          notifyListeners();
        },
      );
      if (ticket != _loadTicket) return;
      _scanBuffer.clear();
      master = assets;
      try {
        sourceLabel = await loader.describeSource();
      } catch (_) {
        sourceLabel = '';
      }
      if (_userMoved || assets.isEmpty) {
        introPhase = IntroPhase.done;
        pendingGlide = false;
        _settleScroll();
      } else {
        pendingGlide = true;
      }
    } catch (error) {
      if (ticket != _loadTicket) return;
      _scanBuffer.clear();
      master = const [];
      this.error = error.toString();
      rawError = error;
      introPhase = IntroPhase.done;
      pendingGlide = false;
    } finally {
      if (ticket == _loadTicket) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> setFolder(String path) async {
    await loader.setImagePath(path);
    await reload();
  }

  Future<void> setImportYears(int years) async {
    final next = _allowedImportYears(years);
    if (importYears == next && _importYearsReady) return;
    importYears = next;
    _importYearsReady = true;
    final prefs = await SharedPreferences.getInstance();
    if (next <= 0) {
      await prefs.remove(importYearsPrefsKey);
    } else {
      await prefs.setInt(importYearsPrefsKey, next);
    }
    await reload();
  }

  Future<MediaFilter> _importFilter() async {
    if (!limitsImportByDate) return const MediaFilter();
    await _readImportYears();
    if (importYears <= 0) return const MediaFilter();
    return MediaFilter(startInclusive: _yearsAgo(importYears));
  }

  Future<void> _readImportYears() async {
    if (_importYearsReady) return;
    final prefs = await SharedPreferences.getInstance();
    importYears = _allowedImportYears(prefs.getInt(importYearsPrefsKey) ?? 0);
    _importYearsReady = true;
  }

  int _allowedImportYears(int years) {
    return const {1, 2, 3, 5}.contains(years) ? years : 0;
  }

  DateTime _yearsAgo(int years) {
    final now = DateTime.now();
    final monthStart = DateTime(now.year - years, now.month, 1);
    final lastDay = DateTime(monthStart.year, monthStart.month + 1, 0).day;
    return DateTime(monthStart.year, monthStart.month, now.day > lastDay ? lastDay : now.day);
  }

  void setQuickRange(QuickRange value) {
    if (quickRange == value) return;
    quickRange = value;
    _takeOver();
    _settleScroll();
    notifyListeners();
  }

  void setKind(MediaKind? value) {
    if (kind == value) return;
    kind = value;
    _takeOver();
    _settleScroll();
    notifyListeners();
  }

  void panBy(double deltaScreenX, {required double viewWidth}) {
    this.viewWidth = viewWidth;
    _browse();
    viewport.panBy(deltaScreenX);
    _settleScroll();
    notifyListeners();
  }

  void zoomAt({
    required double focalScreenX,
    required double factor,
    required double viewWidth,
  }) {
    this.viewWidth = viewWidth;
    _browse();
    _armZoomGesture();
    viewport.zoomAt(
      focalScreenX: focalScreenX,
      factor: factor,
      minPixelsPerDay: TimeScale.fitPixelsPerDay(visible.map((asset) => asset.createdAt), viewWidth),
      maxPixelsPerDay: TimeScale.maxPixelsPerDay,
    );
    _settleScroll();
    notifyListeners();
  }

  void ensureScale(double viewWidth) {
    this.viewWidth = viewWidth;
    if (introPhase != IntroPhase.done) return;
    if (viewWidth <= 0 || viewport.pixelsPerDay <= 0) return;
    final next = TimeScale.clampPixels(
      viewport.pixelsPerDay,
      visible.map((asset) => asset.createdAt),
      viewWidth,
    );
    if ((next - viewport.pixelsPerDay).abs() < 0.01) {
      _settleScroll();
      return;
    }
    final focalDays = (viewport.scrollX + viewWidth / 2) / viewport.pixelsPerDay;
    viewport.pixelsPerDay = next;
    viewport.scrollX = focalDays * next - viewWidth / 2;
    _settleScroll();
    notifyListeners();
  }

  void frameIfNeeded(double viewWidth, double trackCrossExtent) {
    this.viewWidth = viewWidth;
    trackExtent = trackCrossExtent;
    if (viewWidth <= 0 || trackCrossExtent <= 0) return;
    if (pendingGlide && !_userMoved) {
      pendingGlide = false;
      _startGlide();
      return;
    }
    if (introPhase == IntroPhase.glide) return;
    if (!_userMoved && (loading || introPhase == IntroPhase.reveal)) {
      _parkOnToday(force: true);
      return;
    }
    if (loading && visible.isEmpty) return;
    _settleScroll();
  }

  void revealToday(double viewWidth) {
    this.viewWidth = viewWidth;
    _takeOver();
    _parkOnToday(force: true);
    _settleScroll();
    notifyListeners();
  }

  void applyViewport({
    required double pixelsPerDay,
    required double focalDays,
    required double focalScreenX,
    required double viewWidth,
  }) {
    this.viewWidth = viewWidth;
    _browse();
    _armZoomGesture();
    final next = TimeScale.clampPixels(
      pixelsPerDay,
      visible.map((asset) => asset.createdAt),
      viewWidth,
    );
    viewport.pixelsPerDay = next;
    viewport.scrollX = focalDays * next - focalScreenX;
    _settleScroll();
    notifyListeners();
  }

  /// Publish at most once per hundred new files so the timeline is not
  /// rebuilt, and not animated, on every handful of photos.
  void _publishScan(int ticket) {
    if (ticket != _loadTicket || _scanBuffer.isEmpty) return;
    master = [...master, ..._scanBuffer];
    _scanBuffer.clear();
    if (!_userMoved && introPhase == IntroPhase.reveal) _parkOnToday(force: true);
    notifyListeners();
  }

  void _armZoomGesture() {
    zooming = true;
    _zoomIdle?.cancel();
    _zoomIdle = Timer(const Duration(milliseconds: 180), endZoomGesture);
  }

  /// Wheel quiet-period, pinch lift, or the last +/- click.
  void endZoomGesture() {
    _zoomIdle?.cancel();
    _zoomIdle = null;
    if (!zooming) return;
    zooming = false;
    notifyListeners();
  }

  /// While nothing has loaded yet, keep today in the middle of the track.
  void _parkOnToday({bool force = false}) {
    if (!force && !loading && master.isNotEmpty) return;
    if (viewWidth <= 0 || viewport.pixelsPerDay <= 0) return;
    final target = timeDays(DateTime.now()) * viewport.pixelsPerDay - viewWidth * 0.5;
    if ((viewport.scrollX - target).abs() < 0.5) return;
    viewport.scrollX = target;
    notifyListeners();
  }

  void _settleScroll() {
    if (introPhase == IntroPhase.glide) return;
    if (!_userMoved && (loading || introPhase == IntroPhase.reveal || visible.isEmpty)) {
      _parkOnToday(force: true);
      return;
    }
    if (visible.isEmpty || viewWidth <= 0) return;
    final next = clampTimelineScroll(
      scrollX: viewport.scrollX,
      pixelsPerDay: viewport.pixelsPerDay,
      viewWidth: viewWidth,
      dayMarks: visible.map((asset) => timeDays(asset.createdAt.toLocal())),
      edgePad: TimelineMetrics.footprintWidth / 2,
    );
    if ((next - viewport.scrollX).abs() < 0.01) return;
    viewport.scrollX = next;
    notifyListeners();
  }

  TimeResolution resolutionFor(double trackCrossExtent) {
    return TimeScale.resolutionFor(viewport.pixelsPerDay, trackCrossExtent);
  }

  Offset? previewOrigin;

  void openBatch(MediaBatch batch, {Offset? origin}) {
    if (loading || batch.items.isEmpty) return;
    previewIds = [for (final item in batch.items) item.id];
    selectedBatchId = batch.id;
    previewOrigin = origin;
    notifyListeners();
    final slices = previewSlices(batch.items, resolutionFor(trackExtent));
    final page = slices.isEmpty ? batch.items : slices.last.items;
    _enqueueThumbs(page, front: true);
  }

  /// Jump the given photos to the front of the thumbnail queue, in order.
  /// The open preview uses this so the page on screen is decoded first.
  void prioritizeThumbs(List<MediaAsset> items) {
    if (items.isEmpty) return;
    _enqueueThumbs(items, front: true);
  }

  void closePreview() {
    if (previewIds == null) return;
    previewIds = null;
    previewOrigin = null;
    notifyListeners();
  }

  List<MediaAsset> get previewItems {
    final ids = previewIds;
    if (ids == null) return const [];
    final byId = {for (final asset in master) asset.id: asset};
    return [for (final id in ids) if (byId[id] != null) byId[id]!];
  }

  void selectBatch(MediaBatch batch) => openBatch(batch);

  /// Moves the current top cover photo of [batch] to the back and advances
  /// the cover to the next photo underneath it.
  void cycleBatchCover(MediaBatch batch) {
    if (batch.items.length < 2) return;
    final current = batch.resolvedTopIndex;
    final next = positiveMod(current - 1, batch.items.length);
    topIndex[batch.id] = next;
    coverRevision++;
    final preload = <MediaAsset>[
      batch.items[next],
      if (batch.items.length > 2) batch.items[positiveMod(next - 1, batch.items.length)],
    ];
    _enqueueThumbs(preload, front: true);
    notifyListeners();
  }

  void pumpThumbnails(List<MediaBatch> onScreen) {
    final tops = <MediaAsset>[];
    for (final batch in onScreen) {
      final top = batch.topItem;
      if (top == null) continue;
      tops.add(top);
      if (tops.length >= 3) break;
    }
    if (tops.isEmpty) return;
    _enqueueThumbs(tops, front: false);
  }

  /// [front] keeps [items] in the order given and puts that run ahead of
  /// whatever was already waiting. The first item is decoded first.
  void _enqueueThumbs(List<MediaAsset> items, {required bool front}) {
    final incoming = <MediaAsset>[];
    for (final item in items) {
      if (item.hasThumbnail || _thumbGaveUp.contains(item.id) || _thumbInFlight.contains(item.id)) continue;
      final existing = _thumbQueue.indexWhere((queued) => queued.id == item.id);
      if (existing >= 0) {
        if (!front) continue;
        _thumbQueue.removeAt(existing);
      }
      incoming.add(item);
    }
    if (front) {
      _thumbQueue.insertAll(0, incoming);
    } else {
      _thumbQueue.addAll(incoming);
    }
    _drainThumbs();
  }

  void _drainThumbs() {
    final ticket = _loadTicket;
    while (_thumbWorkers < 2 && _thumbQueue.isNotEmpty) {
      final asset = _thumbQueue.removeAt(0);
      if (asset.hasThumbnail || _thumbGaveUp.contains(asset.id) || _thumbInFlight.contains(asset.id)) continue;
      _thumbInFlight.add(asset.id);
      _thumbWorkers++;
      unawaited(_runThumb(asset, ticket));
    }
  }

  Future<void> _runThumb(MediaAsset asset, int ticket) async {
    try {
      final current = _current(asset);
      var updated = await loader.ensureThumbnail(current);
      if (ticket != _loadTicket) return;
      try {
        updated = await loader.ensureDetails(updated);
      } catch (_) {}
      if (ticket != _loadTicket) return;
      if (!updated.hasThumbnail) {
        _thumbGaveUp.add(asset.id);
      } else {
        _replace(updated);
        notifyListeners();
      }
    } catch (_) {
      if (ticket == _loadTicket) _thumbGaveUp.add(asset.id);
    } finally {
      _thumbWorkers--;
      if (ticket == _loadTicket) _thumbInFlight.remove(asset.id);
      if (ticket == _loadTicket) _drainThumbs();
    }
  }

  MediaAsset _current(MediaAsset asset) {
    final index = master.indexWhere((item) => item.id == asset.id);
    return index < 0 ? asset : master[index];
  }

  void _replace(MediaAsset asset) {
    final index = master.indexWhere((item) => item.id == asset.id);
    if (index < 0) return;
    final copy = [...master];
    copy[index] = asset;
    master = copy;
  }

  /// The person took the camera. Keep their place; do not glide back later.
  void _browse() {
    _userMoved = true;
    _glide?.cancel();
    _glide = null;
    pendingGlide = false;
    if (introPhase == IntroPhase.glide) introPhase = IntroPhase.done;
  }

  void _takeOver() {
    _userMoved = true;
    _glide?.cancel();
    _glide = null;
    pendingGlide = false;
    if (introPhase != IntroPhase.done) introPhase = IntroPhase.done;
  }

  void _startGlide() {
    _glide?.cancel();
    final width = viewWidth;
    final track = trackExtent;
    if (width <= 0 || track <= 0) {
      introPhase = IntroPhase.done;
      notifyListeners();
      return;
    }
    final batches = layout(track);
    final from = viewport.scrollX;
    final double target;
    if (batches.isEmpty) {
      target = timeDays(DateTime.now()) * viewport.pixelsPerDay - width * 0.5;
    } else {
      target = clampTimelineScroll(
        scrollX: batches.last.position.dx - width * 0.62,
        pixelsPerDay: viewport.pixelsPerDay,
        viewWidth: width,
        dayMarks: visible.map((asset) => timeDays(asset.createdAt.toLocal())),
        edgePad: TimelineMetrics.footprintWidth / 2,
      );
    }
    final reduce = PlatformDispatcher.instance.accessibilityFeatures.disableAnimations;
    if (reduce || (target - from).abs() < 1.5) {
      viewport.scrollX = target;
      introPhase = IntroPhase.done;
      notifyListeners();
      return;
    }
    introPhase = IntroPhase.glide;
    final started = DateTime.now();
    const ms = 920;
    _glide = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      if (introPhase != IntroPhase.glide) {
        timer.cancel();
        return;
      }
      final raw = (DateTime.now().difference(started).inMilliseconds / ms).clamp(0.0, 1.0);
      final eased = raw < 0.5 ? 2 * raw * raw : 1 - ((-2 * raw + 2) * (-2 * raw + 2)) / 2;
      viewport.scrollX = from + (target - from) * eased;
      if (raw >= 1) {
        timer.cancel();
        _glide = null;
        viewport.scrollX = target;
        introPhase = IntroPhase.done;
        _settleScroll();
      }
      notifyListeners();
    });
    notifyListeners();
  }

  @override
  void dispose() {
    _glide?.cancel();
    _zoomIdle?.cancel();
    _loadTicket++;
    super.dispose();
  }
}
