import 'dart:io';

import 'package:flutter/material.dart';

import '../../models/media_asset.dart';
import '../../timeline/day_number.dart';

/// Renders a media thumbnail (memory bytes, cached file, or warm fallback gradient).
class MediaStill extends StatelessWidget {
  final MediaAsset asset;
  final BoxFit fit;

  const MediaStill({super.key, required this.asset, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    final bytes = asset.thumbnailBytes;
    if (bytes != null && bytes.isNotEmpty) {
      return Image.memory(bytes, fit: fit, gaplessPlayback: true, filterQuality: FilterQuality.low);
    }
    final path = asset.thumbnailPath;
    if (path != null && path.isNotEmpty) {
      return Image.file(
        File(path),
        fit: fit,
        cacheWidth: 480,
        gaplessPlayback: true,
        filterQuality: FilterQuality.low,
      );
    }
    final hue = unitHash(asset.id) * 40 + 18;
    final wash = HSLColor.fromAHSL(1, hue, 0.28, 0.42).toColor();
    final deep = HSLColor.fromAHSL(1, hue + 12, 0.22, 0.24).toColor();
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [wash, deep]),
      ),
    );
  }
}
