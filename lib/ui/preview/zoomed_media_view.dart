import 'dart:io';

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/media_asset.dart';
import '../../theme/app_theme.dart';
import '../video_playback.dart';
import 'image_preview_stage.dart';
import 'media_still.dart';
import 'seamless_preview_image.dart';

const BoxDecoration _previewShadowDecoration = BoxDecoration(
  boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 28, offset: Offset(0, 16))],
);

/// Computes the fitted size of a zoomed photo or video inside [view].
Size fitPreviewPhoto(Size view, {MediaAsset? asset, double videoRatio = 0}) {
  final double aspect;
  if (videoRatio > 0) {
    aspect = videoRatio;
  } else {
    final aw = (asset?.orientedWidth ?? 3).toDouble();
    final ah = (asset?.orientedHeight ?? 2).toDouble();
    aspect = ah <= 0 ? 1.5 : aw / ah;
  }
  return fitPreviewAspect(view, aspect, widthFraction: 0.92, heightFraction: 0.86);
}

/// Returns the platform-appropriate bottom hint label when a photo or video is opened.
String zoomPreviewHint(
  BuildContext context, {
  required bool isVideo,
  bool isLivePhoto = false,
  required bool isMobile,
  required bool isMacOS,
}) {
  final l10n = AppLocalizations.of(context);
  if (isVideo) {
    if (isMobile) return l10n.previewHintVideoMobile;
    if (isMacOS) return l10n.previewHintVideoMac;
    return l10n.previewHintVideoPc;
  }
  if (isLivePhoto && isMobile) return l10n.previewHintLivePhotoMobile;
  if (isMobile) return l10n.previewHintZoomMobile;
  if (isMacOS) return l10n.previewHintZoomMac;
  return l10n.previewHintZoomPc;
}

/// Full-resolution photo surface shown when a still image is opened in preview.
/// Always displays the Polaroid thumbnail immediately underneath and overlays
/// the decoded full-resolution image seamlessly once ready. When [isLivePhoto]
/// is true on mobile, shows a subtle LIVE badge and layers on-demand video
/// playback seamlessly over the still frame.
class OriginalPhotoView extends StatelessWidget {
  final MediaAsset asset;
  final String? path;
  final bool isLivePhoto;
  final VideoPlayback? playback;

  const OriginalPhotoView({
    super.key,
    required this.asset,
    required this.path,
    this.isLivePhoto = false,
    this.playback,
  });

  @override
  Widget build(BuildContext context) {
    final file = path == null || path!.isEmpty ? null : File(path!);
    final player = playback;
    final initialized = player != null && player.initialized;
    final playing = player != null && player.playing;
    final loading = player != null && player.loading;
    final showVideo = initialized && !player.isCompleted;

    final stillLayer = SeamlessPreviewImage(
      itemKey: asset.id,
      decoration: _previewShadowDecoration,
      baseChild: MediaStill(key: ValueKey('still-${asset.id}'), asset: asset, fit: BoxFit.contain),
      highResImage: file == null ? null : FileImage(file),
      highResImageKey: ValueKey('orig-${asset.id}'),
    );

    if (!isLivePhoto && !showVideo && !loading) {
      return stillLayer;
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        stillLayer,
        if (showVideo) player.buildView(context),
        if (loading) const VideoLoadingIndicator(),
        if (isLivePhoto)
          Positioned(
            top: 12,
            left: 12,
            child: IgnorePointer(
              child: LivePhotoBadge(playing: playing),
            ),
          ),
      ],
    );
  }
}

/// Centered dark pill spinner shown while a video or Live Photo is initializing.
class VideoLoadingIndicator extends StatelessWidget {
  const VideoLoadingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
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
    );
  }
}

/// Subtle badge shown in the top-left corner of a zoomed Live Photo on mobile.
class LivePhotoBadge extends StatelessWidget {
  final bool playing;

  const LivePhotoBadge({super.key, required this.playing});

  @override
  Widget build(BuildContext context) {
    final accent = playing ? DeskColors.amber : DeskColors.paper;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xAA1C1814),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: playing ? DeskColors.amber : const Color(0x38F2EAE0),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.motion_photos_on, size: 14, color: accent),
          const SizedBox(width: 4),
          Text(
            AppLocalizations.of(context).livePhotoBadge,
            style: TextStyle(
              color: accent,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Preloaded off-screen neighbor thumbnail shown during horizontal swipe navigation.
class PreviewNeighborView extends StatelessWidget {
  final MediaAsset asset;

  const PreviewNeighborView({super.key, required this.asset});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: _previewShadowDecoration,
      child: MediaStill(key: ValueKey('neighbor-${asset.id}'), asset: asset, fit: BoxFit.contain),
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

    return SeamlessPreviewImage(
      itemKey: asset.id,
      decoration: _previewShadowDecoration,
      baseChild: MediaStill(key: ValueKey('still-${asset.id}'), asset: asset, fit: BoxFit.contain),
      highResChild: initialized ? player.buildView(context) : null,
      overlay: loading ? const VideoLoadingIndicator() : null,
    );
  }
}
