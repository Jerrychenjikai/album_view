import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../models/media_asset.dart';
import '../video_playback.dart';

/// Manages on-demand video playback for a single opened video in `BatchPreview`.
///
/// Nothing is loaded when a video is merely visible in the grid or even opened
/// for static inspection; the file path is resolved and `VideoPlayback` is
/// created only when playback or scrubbing is explicitly triggered. Playback
/// resumes from the last paused position until [clear] is called on exit.
class VideoSession extends ChangeNotifier {
  final Future<String?> Function(MediaAsset asset)? resolveOriginal;
  final Future<String?> Function(MediaAsset asset)? resolveLivePhotoVideo;
  final VideoPlayback Function() playbackFactory;

  VideoPlayback? _playback;
  String? _assetId;
  int _ticket = 0;
  bool _wantPlay = false;
  Duration? _pendingSeek;
  bool _disposed = false;

  VideoSession({
    this.resolveOriginal,
    this.resolveLivePhotoVideo,
    VideoPlayback Function()? playbackFactory,
  }) : playbackFactory = playbackFactory ?? PlatformVideoPlayback.new;

  VideoPlayback? playbackFor(String assetId) => _assetId == assetId ? _playback : null;

  bool get isPlaying => _playback?.playing ?? false;

  double get initializedAspectRatio {
    final p = _playback;
    if (p != null && p.initialized && p.aspectRatio > 0) return p.aspectRatio;
    return 0;
  }

  void _forwardUpdate() {
    if (!_disposed) notifyListeners();
  }

  /// Toggles playback: pauses if playing, otherwise resumes from the last
  /// paused position (or starts from 0 if not yet initialized / at end).
  Future<void> togglePlayPause(MediaAsset asset, {bool isLivePhoto = false}) async {
    if (isPlaying) {
      pause();
    } else {
      await play(asset, isLivePhoto: isLivePhoto);
    }
  }

  Future<void> play(MediaAsset asset, {bool isLivePhoto = false}) async {
    if (_disposed || (asset.kind != MediaKind.video && !isLivePhoto)) return;
    _wantPlay = true;

    final existing = _playback;
    if (existing != null && _assetId == asset.id) {
      if (existing.initialized) {
        final pending = _pendingSeek;
        if (pending != null) {
          _pendingSeek = null;
          await existing.seekTo(pending);
        }
        if (!_disposed && _wantPlay) {
          await existing.play();
        }
      }
      return;
    }

    await _ensureInitialized(asset, isLivePhoto: isLivePhoto);
  }

  Future<void> seekTo(MediaAsset asset, Duration target) async {
    if (_disposed || asset.kind != MediaKind.video) return;
    final clamped = target < Duration.zero ? Duration.zero : target;
    final existing = _playback;
    if (existing != null && _assetId == asset.id) {
      if (existing.initialized) {
        _pendingSeek = null;
        await existing.seekTo(clamped);
      } else {
        _pendingSeek = clamped;
      }
      return;
    }
    _pendingSeek = clamped;
    await _ensureInitialized(asset);
  }

  Future<void> _ensureInitialized(MediaAsset asset, {bool isLivePhoto = false}) async {
    _disposePlayerOnly();
    final ticket = ++_ticket;
    final id = asset.id;

    final playback = playbackFactory();
    _playback = playback;
    _assetId = id;
    playback.addListener(_forwardUpdate);
    notifyListeners();

    final path = isLivePhoto ? await resolveLivePhotoVideo?.call(asset) : await _resolvePath(asset);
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
    if (!playback.initialized) return;

    final pending = _pendingSeek;
    if (pending != null) {
      _pendingSeek = null;
      await playback.seekTo(pending);
      if (_disposed || ticket != _ticket) return;
    }
    if (_wantPlay) {
      await playback.play();
    }
  }

  void pause() {
    _wantPlay = false;
    _playback?.pause();
  }

  /// Stops playback, resets position state, and releases the underlying player.
  void clear() {
    _wantPlay = false;
    _pendingSeek = null;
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
