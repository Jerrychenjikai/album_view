import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/media_asset.dart';
import '../../share/share_card.dart';
import '../../theme/app_theme.dart';

/// Snapshot of photos and settings used to render share card layers and previews.
class ShareRenderPayload {
  final List<Uint8List> photos;
  final List<DateTime?> dates;
  final List<String?> locations;
  final List<String> seeds;
  final String watermark;
  final String languageCode;
  final ShareCaptionFont captionFont;
  final ShareDateFormat dateFormat;
  final bool showHolidayStickers;

  const ShareRenderPayload({
    required this.photos,
    required this.dates,
    required this.locations,
    required this.seeds,
    required this.watermark,
    required this.languageCode,
    required this.captionFont,
    required this.dateFormat,
    required this.showHolidayStickers,
  });
}

/// Lazy-loading thumbnail tile used in `ShareSheet`'s bottom selection strip.
class ShareLazyThumb extends StatefulWidget {
  final MediaAsset asset;
  final void Function(MediaAsset asset) onNeed;

  const ShareLazyThumb({super.key, required this.asset, required this.onNeed});

  @override
  State<ShareLazyThumb> createState() => _ShareLazyThumbState();
}

class _ShareLazyThumbState extends State<ShareLazyThumb> {
  @override
  void initState() {
    super.initState();
    _ask();
  }

  @override
  void didUpdateWidget(ShareLazyThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset.id != widget.asset.id) _ask();
  }

  void _ask() {
    if (widget.asset.hasThumbnail) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.asset.hasThumbnail) return;
      widget.onNeed(widget.asset);
    });
  }

  @override
  Widget build(BuildContext context) {
    final asset = widget.asset;
    final bytes = asset.thumbnailBytes;
    if (bytes != null && bytes.isNotEmpty) {
      return Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
    }
    final path = asset.thumbnailPath;
    if (path != null && path.isNotEmpty) {
      return Image.file(
        File(path),
        fit: BoxFit.cover,
        cacheWidth: 160,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) {
          widget.onNeed(asset);
          return const _ThumbWait();
        },
      );
    }
    return const _ThumbWait();
  }
}

class _ThumbWait extends StatelessWidget {
  const _ThumbWait();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8A7156), Color(0xFF4E4034)],
        ),
      ),
    );
  }
}

/// Computes the nearest photo-aligned horizontal scroll offset for the bottom
/// selection strip in `ShareSheet`.
double nearestSharePhotoEdge(double offset, double stride, double max) {
  if (stride <= 1 || max <= 0) return 0;
  final snapped = (offset / stride).round() * stride;
  final clamped = snapped.clamp(0.0, max);
  return (max - offset).abs() <= (clamped - offset).abs() ? max : clamped;
}

/// One flying photo thumbnail tile in `ShareSheet`'s bottom selection strip.
class ShareFlyingThumb extends StatelessWidget {
  final MediaAsset asset;
  final int index;
  final int count;
  final Offset origin;
  final double t;
  final Size size;
  final EdgeInsets padding;
  final double thumbW;
  final double thumbH;
  final double stride;
  final double strip;
  final int pickOrder;
  final String? badgeLabel;
  final VoidCallback onToggle;
  final VoidCallback onDragDown;
  final ValueChanged<double> onDragDelta;
  final VoidCallback onDragEnd;
  final void Function(MediaAsset asset) onNeedThumb;

  const ShareFlyingThumb({
    super.key,
    required this.asset,
    required this.index,
    required this.count,
    required this.origin,
    required this.t,
    required this.size,
    required this.padding,
    required this.thumbW,
    required this.thumbH,
    required this.stride,
    required this.strip,
    required this.pickOrder,
    this.badgeLabel,
    required this.onToggle,
    required this.onDragDown,
    required this.onDragDelta,
    required this.onDragEnd,
    required this.onNeedThumb,
  });

  @override
  Widget build(BuildContext context) {
    final depth = math.min(3, math.max(0, count - 1 - index));
    final fan = Offset(depth == 0 ? 0 : -depth * 7.0, depth * 5.0);
    final target = Offset(
      padding.left + 12 + index * stride + thumbW / 2 - strip,
      size.height - padding.bottom - 12 - thumbH / 2,
    );
    final center = Offset.lerp(origin + fan, target, t)!;
    final w = 142 + (thumbW - 142) * t;
    final h = 172 + (thumbH - 172) * t;
    final fade = ((t - 0.02) / 0.35).clamp(0.0, 1.0);
    final on = pickOrder >= 0;
    return Positioned(
      left: center.dx - w / 2,
      top: center.dy - h / 2,
      width: w,
      height: h,
      child: IgnorePointer(
        ignoring: t < 0.98,
        child: Opacity(
          opacity: fade,
          child: GestureDetector(
            onTap: onToggle,
            onHorizontalDragDown: (_) => onDragDown(),
            onHorizontalDragUpdate: (event) => onDragDelta(event.delta.dx),
            onHorizontalDragEnd: (_) => onDragEnd(),
            onHorizontalDragCancel: onDragEnd,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFFB59262),
                border: Border.all(color: on ? DeskColors.amber : Colors.transparent, width: 2),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(3, 3, 3, 4 + 4 * t),
                child: Stack(
                  children: [
                    Positioned.fill(child: ShareLazyThumb(asset: asset, onNeed: onNeedThumb)),
                    if (on)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 16),
                          height: 16,
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          alignment: Alignment.center,
                          color: DeskColors.amber,
                          child: Text(
                            badgeLabel ?? '${pickOrder + 1}',
                            style: const TextStyle(
                              color: DeskColors.ink,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
