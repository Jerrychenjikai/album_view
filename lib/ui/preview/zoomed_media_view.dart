import 'dart:io';

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/media_asset.dart';
import '../../theme/app_theme.dart';
import '../video_playback.dart';
import 'media_still.dart';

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
  var w = view.width * 0.92;
  var h = w / aspect;
  final maxH = view.height * 0.86;
  if (h > maxH) {
    h = maxH;
    w = h * aspect;
  }
  return Size(w, h);
}

/// Returns the platform-appropriate bottom hint label when a photo or video is opened.
String zoomPreviewHint(
  BuildContext context, {
  required bool isVideo,
  required bool isMobile,
  required bool isMacOS,
}) {
  final l10n = AppLocalizations.of(context);
  if (isVideo) {
    if (isMobile) return l10n.previewHintVideoMobile;
    if (isMacOS) return l10n.previewHintVideoMac;
    return l10n.previewHintVideoPc;
  }
  if (isMobile) return l10n.previewHintZoomMobile;
  if (isMacOS) return l10n.previewHintZoomMac;
  return l10n.previewHintZoomPc;
}

/// Positions an off-screen preloaded neighbor thumbnail to the left (`side == -1`)
/// or right (`side == 1`) of the active previewed media.
Widget buildPreviewNeighborLayer({
  required MediaAsset asset,
  required int side,
  required Size view,
  required double pageStride,
  required double swipeDx,
}) {
  final safeView = view == Size.zero ? const Size(1, 1) : view;
  final fitted = fitPreviewPhoto(safeView, asset: asset);
  final rect = Rect.fromCenter(
    center: Offset(safeView.width / 2 + side * pageStride + swipeDx, safeView.height / 2),
    width: fitted.width,
    height: fitted.height,
  );
  return Positioned(
    key: ValueKey('neighbor-pos-${asset.id}'),
    left: rect.left,
    top: rect.top,
    width: rect.width,
    height: rect.height,
    child: IgnorePointer(child: PreviewNeighborView(asset: asset)),
  );
}

/// Full-resolution photo surface shown when a still image is opened in preview.
/// Always displays the Polaroid thumbnail immediately underneath and overlays
/// the decoded full-resolution image seamlessly once ready.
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
      child: Stack(
        fit: StackFit.expand,
        children: [
          MediaStill(key: ValueKey('still-${asset.id}'), asset: asset, fit: BoxFit.contain),
          if (file != null)
            Image.file(
              file,
              key: ValueKey('orig-${asset.id}'),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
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
      decoration: const BoxDecoration(
        boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 28, offset: Offset(0, 16))],
      ),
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

    return DecoratedBox(
      decoration: const BoxDecoration(
        boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 28, offset: Offset(0, 16))],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          MediaStill(key: ValueKey('still-${asset.id}'), asset: asset, fit: BoxFit.contain),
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
