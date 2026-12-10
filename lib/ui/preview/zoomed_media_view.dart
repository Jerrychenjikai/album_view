import 'dart:io';

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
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

/// Poster frame + on-demand video surface + playback status HUD for opened videos.
class OriginalVideoView extends StatelessWidget {
  final MediaAsset asset;
  final VideoPlayback? playback;

  const OriginalVideoView({super.key, required this.asset, required this.playback});

  String _format(Duration d) {
    final total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final m = total ~/ 60;
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final player = playback;
    final initialized = player != null && player.initialized;
    final playing = player != null && player.playing;
    final loading = player != null && player.loading;
    final total = initialized && player.duration > Duration.zero ? player.duration : (asset.duration ?? Duration.zero);
    final pos = initialized ? player.position : Duration.zero;
    final progress = total.inMilliseconds > 0
        ? (pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0).toDouble()
        : 0.0;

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
          Positioned(
            left: 10,
            bottom: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xCC1C1814),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 14,
                    color: DeskColors.paper,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    playing && total > Duration.zero
                        ? '${_format(pos)} / ${_format(total)}'
                        : (asset.durationLabel.isEmpty
                            ? AppLocalizations.of(context).videoBadge
                            : asset.durationLabel),
                    style: const TextStyle(color: DeskColors.paper, fontSize: 11, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ),
          if (playing && total > Duration.zero)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 3,
              child: ColoredBox(
                color: const Color(0x44FFFFFF),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: progress,
                  child: const ColoredBox(color: DeskColors.amber),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
