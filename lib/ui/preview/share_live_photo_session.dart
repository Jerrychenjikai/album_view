import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/media_asset.dart';
import '../../share/share_card.dart';
import '../video_playback.dart';
import 'zoomed_media_view.dart';

/// Coordinates simultaneous on-demand playback of up to 3 Live Photo videos
/// inside `ShareSheet`'s share card preview.
class ShareLivePhotoSession extends ChangeNotifier {
  final Future<String?> Function(MediaAsset asset)? resolveLivePhotoVideo;
  final VideoPlayback Function() playbackFactory;

  final Map<String, VideoPlayback> _players = {};
  final Map<String, bool> _includeAudioById = {};
  int _ticket = 0;
  bool _resolving = false;
  bool _disposed = false;

  ShareLivePhotoSession({
    this.resolveLivePhotoVideo,
    VideoPlayback Function()? playbackFactory,
  }) : playbackFactory = playbackFactory ?? PlatformVideoPlayback.new;

  bool get anyPlaying => _players.values.any((p) => p.playing);

  bool get anyLoading => _resolving || _players.values.any((p) => p.loading);

  /// Returns the active player for [assetId] when it should be displayed on
  /// top of the static share card (hides once all videos have finished).
  VideoPlayback? activePlaybackFor(String assetId) {
    final player = _players[assetId];
    if (player == null || !player.initialized) return null;
    if (!anyPlaying && _players.values.every((p) => !p.initialized || p.isCompleted)) {
      return null;
    }
    return player;
  }

  void _forwardUpdate() {
    if (!_disposed) notifyListeners();
  }

  /// Single-tap toggle: pauses all if any is playing, otherwise loads and plays
  /// all [liveAssets] simultaneously with per-asset volume settings.
  Future<void> togglePlayPause(
    List<MediaAsset> liveAssets, {
    Map<String, bool> includeAudioById = const {},
  }) async {
    if (_disposed || liveAssets.isEmpty) return;
    if (anyPlaying) {
      pauseAll();
      return;
    }
    await playAll(liveAssets, includeAudioById: includeAudioById);
  }

  Future<void> playAll(
    List<MediaAsset> liveAssets, {
    Map<String, bool> includeAudioById = const {},
  }) async {
    if (_disposed || liveAssets.isEmpty) return;
    _includeAudioById
      ..clear()
      ..addAll(includeAudioById);
    final ids = liveAssets.map((a) => a.id).toSet();
    final sameSet = _players.length == ids.length && ids.every(_players.containsKey);

    if (sameSet && _players.values.every((p) => p.initialized)) {
      if (_players.values.every((p) => p.isCompleted)) {
        await Future.wait([for (final p in _players.values) p.seekTo(Duration.zero)]);
        if (_disposed) return;
      }
      await Future.wait([
        for (final entry in _players.entries)
          entry.value.setVolume((_includeAudioById[entry.key] ?? true) ? 1.0 : 0.0),
      ]);
      if (_disposed) return;
      await Future.wait([for (final p in _players.values) p.play()]);
      if (_disposed) return;
      await Future.wait([
        for (final entry in _players.entries)
          entry.value.setVolume((_includeAudioById[entry.key] ?? true) ? 1.0 : 0.0),
      ]);
      return;
    }

    clear();
    _includeAudioById.addAll(includeAudioById);
    final ticket = ++_ticket;
    _resolving = true;
    notifyListeners();

    final resolve = resolveLivePhotoVideo;
    if (resolve == null) {
      _resolving = false;
      notifyListeners();
      return;
    }

    final resolvedEntries = await Future.wait(
      liveAssets.map((asset) async {
        try {
          final path = await resolve(asset);
          return (asset: asset, path: path);
        } catch (_) {
          return (asset: asset, path: null);
        }
      }),
    );

    if (_disposed || ticket != _ticket) return;
    _resolving = false;

    final toInit = <({String id, String path, VideoPlayback player})>[];
    for (final entry in resolvedEntries) {
      final path = entry.path;
      if (path == null || path.isEmpty) continue;
      final player = playbackFactory();
      player.addListener(_forwardUpdate);
      _players[entry.asset.id] = player;
      toInit.add((id: entry.asset.id, path: path, player: player));
    }
    notifyListeners();

    if (toInit.isEmpty) return;

    await Future.wait(toInit.map((item) => item.player.initialize(item.path)));
    if (_disposed || ticket != _ticket) return;

    final ready = [for (final item in toInit) if (item.player.initialized) item];
    if (ready.isEmpty) return;
    await Future.wait([
      for (final item in ready)
        item.player.setVolume((_includeAudioById[item.id] ?? true) ? 1.0 : 0.0),
    ]);
    if (_disposed || ticket != _ticket) return;
    await Future.wait(ready.map((item) => item.player.play()));
    if (_disposed || ticket != _ticket) return;
    await Future.wait([
      for (final item in ready)
        item.player.setVolume((_includeAudioById[item.id] ?? true) ? 1.0 : 0.0),
    ]);
  }

  void updateAudio(String assetId, bool includeAudio) {
    _includeAudioById[assetId] = includeAudio;
    final player = _players[assetId];
    if (player == null || !player.initialized) return;
    player.setVolume(includeAudio ? 1.0 : 0.0);
  }

  void pauseAll() {
    for (final player in _players.values) {
      player.pause();
    }
    if (!_disposed) notifyListeners();
  }

  void clear() {
    _ticket++;
    _resolving = false;
    if (_players.isEmpty) return;
    final old = List<VideoPlayback>.from(_players.values);
    _players.clear();
    for (final player in old) {
      player.removeListener(_forwardUpdate);
      player.dispose();
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    clear();
    super.dispose();
  }
}

/// Renders simultaneous Live Photo video overlays aligned to the exact photo
/// windows of the current share card style, interleaved with Dart-rendered
/// transparent [layers] (borders, drop shadows, pushpins, stickers, captions)
/// so lower videos never bleed over upper Polaroid borders or stickers.
class ShareLivePreviewOverlay extends StatelessWidget {
  final String styleId;
  final List<MediaAsset> pickedAssets;
  final ShareLivePhotoSession session;
  final ShareCardLayers? layers;
  final bool showBadge;

  const ShareLivePreviewOverlay({
    super.key,
    required this.styleId,
    required this.pickedAssets,
    required this.session,
    this.layers,
    required this.showBadge,
  });

  @override
  Widget build(BuildContext context) {
    final activeLayers = layers;
    final hasAnyActiveVideo = pickedAssets.any((a) => session.activePlaybackFor(a.id) != null);
    final slots = sharePhotoSlots(styleId: styleId, photoCount: pickedAssets.length);

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardW = constraints.maxWidth;
        final cardH = constraints.maxHeight;
        if (cardW <= 0 || cardH <= 0) return const SizedBox.shrink();

        return Stack(
          fit: StackFit.expand,
          children: [
            if (hasAnyActiveVideo && activeLayers != null && activeLayers.liveLayers.isNotEmpty) ...[
              if (activeLayers.basePng.isNotEmpty)
                IgnorePointer(
                  child: Image.memory(activeLayers.basePng, fit: BoxFit.fill, gaplessPlayback: true),
                ),
              for (final layer in activeLayers.liveLayers) ...[
                if (layer.slot.photoIndex < pickedAssets.length)
                  _buildSlotVideo(context, layer.slot, pickedAssets[layer.slot.photoIndex], cardW, cardH),
                if (layer.overlayPng.isNotEmpty)
                  IgnorePointer(
                    child: Image.memory(layer.overlayPng, fit: BoxFit.fill, gaplessPlayback: true),
                  ),
              ],
            ] else if (hasAnyActiveVideo) ...[
              for (final slot in slots)
                if (slot.photoIndex < pickedAssets.length)
                  _buildSlotVideo(context, slot, pickedAssets[slot.photoIndex], cardW, cardH),
            ],
            if (session.anyLoading) const VideoLoadingIndicator(),
            if (showBadge)
              Positioned(
                top: 12,
                left: 12,
                child: IgnorePointer(
                  child: LivePhotoBadge(playing: session.anyPlaying),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildSlotVideo(
    BuildContext context,
    SharePhotoSlot slot,
    MediaAsset asset,
    double cardW,
    double cardH,
  ) {
    final player = session.activePlaybackFor(asset.id);
    if (player == null) return const SizedBox.shrink();

    final quad = slot.quad;
    if (quad != null && quad.length == 4) {
      return _buildQuadSlotVideo(context, quad, player, cardW, cardH);
    }

    final winW = slot.width * cardW;
    final winH = slot.height * cardH;
    final left = slot.centerX * cardW - winW / 2;
    final top = slot.centerY * cardH - winH / 2;
    final radius = slot.cornerRadius * cardW;

    Widget video = SizedBox(
      width: winW,
      height: winH,
      child: ClipRRect(
        borderRadius: radius > 0 ? BorderRadius.circular(radius) : BorderRadius.zero,
        child: FittedBox(
          fit: BoxFit.cover,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(
            width: player.aspectRatio > 0 ? winH * player.aspectRatio : winW,
            height: winH,
            child: player.buildView(context),
          ),
        ),
      ),
    );

    if (slot.grayscale) {
      video = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0, 0, 0, 1, 0,
        ]),
        child: video,
      );
    }

    if (slot.rotation != 0) {
      video = Transform.rotate(angle: slot.rotation, child: video);
    }

    return Positioned(
      left: left,
      top: top,
      width: winW,
      height: winH,
      child: IgnorePointer(child: video),
    );
  }

  /// Clips and warps a video widget into an irregular 4-point quadrilateral
  /// matching `_drawIntoQuad` in `lib/share/share_frames.dart`.
  Widget _buildQuadSlotVideo(
    BuildContext context,
    List<Offset> normQuad,
    VideoPlayback player,
    double cardW,
    double cardH,
  ) {
    final pts = [for (final p in normQuad) Offset(p.dx * cardW, p.dy * cardH)];
    final tl = pts[0];
    final tr = pts[1];
    final bl = pts[3];
    final ex = tr.dx - tl.dx;
    final ey = tr.dy - tl.dy;
    final fx = bl.dx - tl.dx;
    final fy = bl.dy - tl.dy;
    final det = ex * fy - ey * fx;
    if (det.abs() < 1e-4) return const SizedBox.shrink();

    var scale = 1.0;
    for (final pt in pts) {
      final vx = pt.dx - tl.dx;
      final vy = pt.dy - tl.dy;
      final u = (vx * fy - vy * fx) / det;
      final v = (ex * vy - ey * vx) / det;
      scale = math.max(scale, math.max((u - 0.5).abs() * 2, (v - 0.5).abs() * 2));
    }
    scale *= 1.012;
    final center = Offset((tr.dx + bl.dx) / 2, (tr.dy + bl.dy) / 2);
    Offset grow(Offset pt) => center + (pt - center) * scale;
    final gtl = grow(tl);
    final gtr = grow(tr);
    final gbl = grow(bl);

    final destW = (gtr - gtl).distance;
    final destH = (gbl - gtl).distance;
    if (destW <= 0 || destH <= 0) return const SizedBox.shrink();

    final a = (gtr.dx - gtl.dx) / destW;
    final b = (gtr.dy - gtl.dy) / destW;
    final c = (gbl.dx - gtl.dx) / destH;
    final d = (gbl.dy - gtl.dy) / destH;
    final matrix = Matrix4.fromFloat64List(
      Float64List.fromList([
        a, b, 0, 0,
        c, d, 0, 0,
        0, 0, 1, 0,
        gtl.dx, gtl.dy, 0, 1,
      ]),
    );

    return Positioned.fill(
      child: IgnorePointer(
        child: ClipPath(
          clipper: _QuadClipper(pts),
          child: Transform(
            transform: matrix,
            alignment: Alignment.topLeft,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: destW,
                height: destH,
                child: FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(
                    width: player.aspectRatio > 0 ? destH * player.aspectRatio : destW,
                    height: destH,
                    child: player.buildView(context),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuadClipper extends CustomClipper<Path> {
  final List<Offset> points;

  const _QuadClipper(this.points);

  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(points[0].dx, points[0].dy)
      ..lineTo(points[1].dx, points[1].dy)
      ..lineTo(points[2].dx, points[2].dy)
      ..lineTo(points[3].dx, points[3].dy)
      ..close();
  }

  @override
  bool shouldReclip(_QuadClipper oldClipper) => true;
}
