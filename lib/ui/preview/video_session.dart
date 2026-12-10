import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../models/media_asset.dart';
import '../video_playback.dart';

/// Manages on-demand video playback for a single opened video in `BatchPreview`.
///
/// Nothing is loaded when a video is merely visible in the grid or even opened
/// for static inspection; the file path is resolved and `VideoPlayback` is
/// created only when playback is explicitly triggered.
class VideoSession extends ChangeNotifier {
  final Future<String?> Function(MediaAsset asset)? resolveOriginal;
  final VideoPlayback Function() playbackFactory;

  VideoPlayback? _playback;
  String? _assetId;
  int _ticket = 0;
  bool _wantPlay = false;
  bool _holdPlaying = false;
  Timer? _holdTimer;
  bool _disposed = false;

  VideoSession({
    this.resolveOriginal,
    VideoPlayback Function()? playbackFactory,
  }) : playbackFactory = playbackFactory ?? PlatformVideoPlayback.new;

  VideoPlayback? playbackFor(String assetId) => _assetId == assetId ? _playback : null;

  bool get isHolding => _holdPlaying;

  bool get isPlaying => _playback?.playing ?? false;

  double get initializedAspectRatio {
    final p = _playback;
    if (p != null && p.initialized && p.aspectRatio > 0) return p.aspectRatio;
    return 0;
  }

  void _forwardUpdate() {
    if (!_disposed) notifyListeners();
  }

  /// Starts a mobile long-press timer that triggers `playFromStart` if the
  /// finger stays motionless for 220ms.
  void scheduleHoldPlay({
    required MediaAsset asset,
    required bool Function() canStart,
  }) {
    cancelHold();
    _holdTimer = Timer(const Duration(milliseconds: 220), () {
      if (_disposed || !canStart()) return;
      _holdPlaying = true;
      playFromStart(asset);
    });
  }

  /// Cancels any pending mobile hold timer and pauses if currently hold-playing.
  void cancelHold({bool pauseIfPlaying = true}) {
    _holdTimer?.cancel();
    _holdTimer = null;
    if (_holdPlaying) {
      _holdPlaying = false;
      if (pauseIfPlaying) pause();
    }
  }

  /// Toggles playback for desktop Spacebar: pauses if playing, otherwise plays
  /// from the beginning.
  Future<void> toggleFromStart(MediaAsset asset) async {
    if (isPlaying) {
      pause();
    } else {
      await playFromStart(asset);
    }
  }

  Future<void> playFromStart(MediaAsset asset) async {
    if (_disposed || asset.kind != MediaKind.video) return;
    _wantPlay = true;

    final existing = _playback;
    if (existing != null && _assetId == asset.id) {
      if (existing.initialized) {
        await existing.playFromStart();
      }
      return;
    }

    _disposePlayerOnly();
    _wantPlay = true;
    final ticket = ++_ticket;
    final id = asset.id;

    final playback = playbackFactory();
    _playback = playback;
    _assetId = id;
    playback.addListener(_forwardUpdate);
    notifyListeners();

    final path = await _resolvePath(asset);
    if (_disposed || ticket != _ticket) {
      if (identical(_playback, playback)) _disposePlayerOnly();
      return;
    }
    if (path == null || path.isEmpty) {
      if (identical(_playback, playback)) _disposePlayerOnly();
      return;
    }

    await playback.initialize(path);
    if (_disposed || ticket != _ticket) {
      if (identical(_playback, playback)) _disposePlayerOnly();
      return;
    }
    if (_wantPlay && playback.initialized) {
      await playback.playFromStart();
    }
  }

  void pause() {
    _wantPlay = false;
    _playback?.pause();
  }

  /// Stops playback and releases the underlying player immediately.
  void clear() {
    _wantPlay = false;
    _holdTimer?.cancel();
    _holdTimer = null;
    _holdPlaying = false;
    _disposePlayerOnly();
  }

  void _disposePlayerOnly() {
    _ticket++;
    final playback = _playback;
    _playback = null;
    _assetId = null;
    if (playback != null) {
      playback.removeListener(_forwardUpdate);
      playback.dispose();
    }
  }

  Future<String?> _resolvePath(MediaAsset asset) async {
    final direct = asset.filePath;
    if (direct.isNotEmpty && File(direct).existsSync()) return direct;
    final resolve = resolveOriginal;
    if (resolve != null) {
      final resolved = await resolve(asset);
      if (resolved != null && resolved.isNotEmpty) return resolved;
    }
    return direct.isNotEmpty ? direct : null;
  }

  @override
  void dispose() {
    _disposed = true;
    clear();
    super.dispose();
  }
}
