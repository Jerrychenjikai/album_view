import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Minimal cross-platform playback interface used by `BatchPreview` when a
/// video is opened and playback is requested.
abstract class VideoPlayback extends ChangeNotifier {
  bool get initialized;
  bool get playing;
  bool get loading;
  String? get error;
  Duration get position;
  Duration get duration;
  double get aspectRatio;

  /// True once playback has reached the end of the clip and stopped.
  bool get isCompleted =>
      initialized &&
      !playing &&
      duration > Duration.zero &&
      position >= duration - const Duration(milliseconds: 100);

  Future<void> initialize(String path);
  Future<void> play();
  Future<void> pause();
  Future<void> seekTo(Duration position);
  Future<void> setVolume(double volume) async {}
  Widget buildView(BuildContext context);
}

/// Default implementation backed by `video_player` (AVFoundation on iOS/macOS,
/// ExoPlayer on Android, `video_player_win` Media Foundation on Windows).
class PlatformVideoPlayback extends VideoPlayback {
  VideoPlayerController? _controller;
  bool _loading = false;
  bool _disposed = false;
  String? _error;

  @override
  bool get initialized => _controller?.value.isInitialized ?? false;

  @override
  bool get playing => _controller?.value.isPlaying ?? false;

  @override
  bool get loading => _loading;

  @override
  String? get error => _error;

  @override
  Duration get position => _controller?.value.position ?? Duration.zero;

  @override
  Duration get duration => _controller?.value.duration ?? Duration.zero;

  @override
  double get aspectRatio {
    final ratio = _controller?.value.aspectRatio ?? 0;
    return ratio > 0 && ratio.isFinite ? ratio : 0;
  }

  void _onControllerUpdate() {
    if (_disposed) return;
    final err = _controller?.value.errorDescription;
    if (err != null && err.isNotEmpty) {
      _error = err;
    }
    notifyListeners();
  }

  @override
  Future<void> initialize(String path) async {
    if (_disposed) return;
    _loading = true;
    _error = null;
    notifyListeners();
    final controller = VideoPlayerController.file(
      File(path),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _controller = controller;
    controller.addListener(_onControllerUpdate);
    try {
      await controller.initialize();
      if (_disposed) {
        controller.removeListener(_onControllerUpdate);
        await controller.dispose();
        return;
      }
      _loading = false;
      notifyListeners();
    } catch (e) {
      _loading = false;
      _error = e.toString();
      if (!_disposed) notifyListeners();
    }
  }

  @override
  Future<void> play() async {
    final controller = _controller;
    if (_disposed || controller == null || !controller.value.isInitialized) return;
    final dur = controller.value.duration;
    final pos = controller.value.position;
    if (dur > Duration.zero && pos >= dur - const Duration(milliseconds: 100)) {
      await controller.seekTo(Duration.zero);
      if (_disposed) return;
    }
    await controller.play();
  }

  @override
  Future<void> pause() async {
    final controller = _controller;
    if (_disposed || controller == null || !controller.value.isInitialized) return;
    await controller.pause();
  }

  @override
  Future<void> seekTo(Duration position) async {
    final controller = _controller;
    if (_disposed || controller == null || !controller.value.isInitialized) return;
    final dur = controller.value.duration;
    final clamped = position < Duration.zero
        ? Duration.zero
        : (dur > Duration.zero && position > dur ? dur : position);
    await controller.seekTo(clamped);
  }

  @override
  Future<void> setVolume(double volume) async {
    final controller = _controller;
    if (_disposed || controller == null || !controller.value.isInitialized) return;
    await controller.setVolume(volume.clamp(0.0, 1.0));
  }

  @override
  Widget buildView(BuildContext context) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox.shrink();
    }
    final size = controller.value.size;
    if (size.width <= 0 || size.height <= 0) {
      return VideoPlayer(controller);
    }
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: size.width,
        height: size.height,
        child: VideoPlayer(controller),
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      controller.removeListener(_onControllerUpdate);
      controller.dispose();
    }
    super.dispose();
  }
}
