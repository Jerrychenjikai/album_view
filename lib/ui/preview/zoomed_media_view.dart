import 'dart:io';

import 'package:flutter/material.dart';

import '../../models/media_asset.dart';
import '../../theme/app_theme.dart';
import '../video_playback.dart';
import 'media_still.dart';

/// Full-resolution photo surface shown when a still image is opened in preview.
class OriginalPhotoView extends StatelessWidget {
  final MediaAsset asset;
  final String? path;

  const OriginalPhotoView({super.key, required this.asset, required this.path});

  @override
  Widget build(BuildContext context) {
    final file = path == null || path!.isEmpty ? null : File(path!);
    return DecoratedBox(
      decoration: const BoxDecoration(
        boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 28, offset: Offset(0, 16))],
      ),
      child: file == null
          ? MediaStill(asset: asset, fit: BoxFit.contain)
          : Image.file(
              file,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => MediaStill(asset: asset, fit: BoxFit.contain),
            ),
    );
  }
}

/// Poster frame + on-demand video surface for opened videos.
class OriginalVideoView extends StatelessWidget {
  final MediaAsset asset;
  final VideoPlayback? playback;

  const OriginalVideoView({super.key, required this.asset, required this.playback});

  @override
  Widget build(BuildContext context) {
    final player = playback;
    final initialized = player != null && player.initialized;
    final loading = player != null && player.loading;

    return DecoratedBox(
      decoration: const BoxDecoration(
        boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 28, offset: Offset(0, 16))],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          MediaStill(asset: asset, fit: BoxFit.contain),
          if (initialized) player.buildView(context),
          if (loading)
            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xAA1C1814),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: DeskColors.paper),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
