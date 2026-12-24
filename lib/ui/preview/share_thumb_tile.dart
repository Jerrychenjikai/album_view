import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/media_asset.dart';
import '../../share/share_card.dart';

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
