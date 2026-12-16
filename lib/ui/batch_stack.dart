import 'dart:io';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/holiday.dart';
import '../models/media_asset.dart';
import '../models/media_batch.dart';
import '../theme/app_theme.dart';
import '../timeline/day_number.dart';
import '../timeline/time_resolution.dart';
import '../timeline/timeline_metrics.dart';
import 'holiday_sticker.dart';

class BatchStack extends StatelessWidget {
  final MediaBatch batch;
  final VoidCallback onTap;
  final TimeResolution? resolution;
  final double dragDy;
  final double? cycleProgress;
  final int cycleDirection;
  final double cycleStartDy;

  const BatchStack({
    super.key,
    required this.batch,
    required this.onTap,
    this.resolution,
    this.dragDy = 0,
    this.cycleProgress,
    this.cycleDirection = -1,
    this.cycleStartDy = 0,
  });

  @override
  Widget build(BuildContext context) {
    final items = batch.items;
    if (items.isEmpty) return const SizedBox.shrink();
    final top = batch.resolvedTopIndex;
    final under = items.length < 4 ? items.length - 1 : 3;
    final holiday = resolution != null ? HolidayRegistry.findHolidayForBatch(batch, resolution!) : null;
    final caption = _caption(batch, context);
    final city = batch.dominantCity == null
        ? null
        : localizeCityName(batch.dominantCity!, Localizations.localeOf(context).languageCode);
    final seed = '${batch.id}-batch';

    final children = <Widget>[];
    if (cycleProgress == null || items.length < 2) {
      final layers = <int>[];
      for (var depth = under; depth >= 1; depth--) {
        layers.add(positiveMod(top - depth, items.length));
      }
      layers.add(top);
      final clampedDrag = dragDy.clamp(-72.0, 72.0).toDouble();
      for (var i = 0; i < layers.length; i++) {
        final isTop = layers[i] == top;
        final depth = (layers.length - 1 - i).toDouble();
        final extraDy = isTop ? clampedDrag * 0.55 : 0.0;
        final extraAngle = isTop ? clampedDrag * 0.0012 : 0.0;
        final extraScale = isTop ? 1.0 + (clampedDrag.abs() / 72.0) * 0.04 : 1.0;
        children.add(
          _Print(
            key: ValueKey(items[layers[i]].id),
            asset: items[layers[i]],
            depthFromTop: depth,
            baseRotation: batch.rotation,
            caption: caption,
            city: city,
            showCaption: isTop,
            holiday: isTop ? holiday : null,
            seed: seed,
            extraOffset: Offset(0, extraDy),
            extraRotation: extraAngle,
            scale: extraScale,
          ),
        );
      }
    } else {
      final t = cycleProgress!.clamp(0.0, 1.0);
      final dir = cycleDirection >= 0 ? 1 : -1;
      final shift = Curves.easeOutCubic.transform(t);
      final newTop = positiveMod(top - 1, items.length);
      final startDy = cycleStartDy.clamp(-72.0, 72.0).toDouble() * 0.55;
      final startRot = cycleStartDy.clamp(-72.0, 72.0).toDouble() * 0.0012;
      final peakY = dir * (TimelineMetrics.cardHeight * 0.58);
      const peakX = -10.0;
      final backX = -under * 7.0;
      final backY = under * 5.0;
      final backAngle = under * 0.035 * (under.isOdd ? -1 : 1);

      final bool behindStack = t > 0.5;
      final double topX;
      final double topY;
      final double topRot;
      final double topScale;
      if (!behindStack) {
        final u = Curves.easeOutCubic.transform(t / 0.5);
        topX = lerpDouble(0.0, peakX, u)!;
        topY = lerpDouble(startDy, peakY, u)!;
        topRot = lerpDouble(startRot, dir * 0.11, u)!;
        topScale = lerpDouble(1.0, 0.96, u)!;
      } else {
        final u = Curves.easeInOutCubic.transform((t - 0.5) / 0.5);
        topX = lerpDouble(peakX, backX, u)!;
        topY = lerpDouble(peakY, backY, u)!;
        topRot = lerpDouble(dir * 0.11, backAngle, u)!;
        topScale = lerpDouble(0.96, 1.0, u)!;
      }
      final topOpacity = items.length > 4 && t > 0.8 ? (1.0 - (t - 0.8) / 0.2).clamp(0.0, 1.0) : 1.0;

      final movingTop = Opacity(
        key: ValueKey(items[top].id),
        opacity: topOpacity,
        child: _Print(
          asset: items[top],
          depthFromTop: 0,
          baseRotation: batch.rotation,
          caption: caption,
          city: city,
          showCaption: !behindStack,
          holiday: !behindStack ? holiday : null,
          seed: seed,
          extraOffset: Offset(topX, topY),
          extraRotation: topRot,
          scale: topScale,
        ),
      );

      if (behindStack) children.add(movingTop);

      for (var depth = under; depth >= 1; depth--) {
        final idx = positiveMod(top - depth, items.length);
        final isNewTop = idx == newTop;
        children.add(
          _Print(
            key: ValueKey(items[idx].id),
            asset: items[idx],
            depthFromTop: depth - shift,
            baseRotation: batch.rotation,
            caption: caption,
            city: city,
            showCaption: isNewTop && behindStack,
            holiday: isNewTop && behindStack ? holiday : null,
            seed: seed,
          ),
        );
      }

      if (!behindStack) children.add(movingTop);
    }

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: TimelineMetrics.cardWidth + TimelineMetrics.fan * 2,
        height: TimelineMetrics.cardHeight + TimelineMetrics.fan,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: children,
        ),
      ),
    );
  }

  String _caption(MediaBatch batch, BuildContext context) {
    final locale = Localizations.localeOf(context);
    final count = batch.items.length;
    final String label;
    if (resolution != null && batch.items.isNotEmpty) {
      label = bucketFor(batch.items.first.createdAt.toLocal(), resolution!, locale: locale).label;
    } else if (batch.label.isNotEmpty && locale.languageCode == 'zh') {
      label = batch.label;
    } else {
      label = locale.languageCode == 'zh'
          ? '${batch.day.month}月${batch.day.day}日'
          : enMonthDay(batch.day);
    }
    if (count <= 1) return label;
    return '$label · $count';
  }
}

class _Print extends StatelessWidget {
  final MediaAsset asset;
  final double depthFromTop;
  final double baseRotation;
  final String caption;
  final String? city;
  final bool showCaption;
  final Holiday? holiday;
  final String seed;
  final Offset extraOffset;
  final double extraRotation;
  final double scale;

  const _Print({
    super.key,
    required this.asset,
    required this.depthFromTop,
    required this.baseRotation,
    required this.caption,
    required this.city,
    required this.showCaption,
    this.holiday,
    this.seed = '',
    this.extraOffset = Offset.zero,
    this.extraRotation = 0,
    this.scale = 1,
  });

  @override
  Widget build(BuildContext context) {
    final dx = -depthFromTop * 7.0 + extraOffset.dx;
    final dy = depthFromTop * 5.0 + extraOffset.dy;
    final sign = depthFromTop.round().isOdd ? -1.0 : 1.0;
    final angle = baseRotation + depthFromTop * 0.035 * sign + extraRotation;
    Widget card = Container(
      width: TimelineMetrics.cardWidth,
      height: TimelineMetrics.cardHeight,
      decoration: BoxDecoration(
        color: DeskColors.paper,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: const Color(0xFFE4DCCB)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF000000).withOpacity(0.38),
            blurRadius: 14,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(7, 7, 7, 8),
      child: Column(
        children: [
          Expanded(child: ClipRect(child: _Preview(asset: asset))),
          const SizedBox(height: 6),
          SizedBox(
            height: 28,
            width: double.infinity,
            child: showCaption
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: DeskColors.ink,
                          fontSize: 11,
                          height: 1.15,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                      Text(
                        city ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF6E6558),
                          fontSize: 10,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );

    if (holiday != null) {
      card = Stack(
        clipBehavior: Clip.none,
        children: [
          card,
          HolidayStickerWidget.forBatch(
            holiday: holiday!,
            seed: seed,
            cardWidth: TimelineMetrics.cardWidth,
            cardHeight: TimelineMetrics.cardHeight,
          ),
        ],
      );
    }

    return Transform.translate(
      offset: Offset(dx, dy),
      child: Transform.scale(
        scale: scale,
        child: Transform.rotate(
          angle: angle,
          child: card,
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  final MediaAsset asset;
  const _Preview({required this.asset});

  @override
  Widget build(BuildContext context) {
    final bytes = asset.thumbnailBytes;
    Widget image;
    if (bytes != null && bytes.isNotEmpty) {
      image = Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true, filterQuality: FilterQuality.medium);
    } else if (asset.thumbnailPath != null && asset.thumbnailPath!.isNotEmpty) {
      image = Image.file(
        File(asset.thumbnailPath!),
        fit: BoxFit.cover,
        cacheWidth: 360,
        gaplessPlayback: true,
        filterQuality: FilterQuality.low,
      );
    } else {
      image = _Fallback(asset: asset);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        image,
        if (asset.kind == MediaKind.video)
          Align(
            alignment: Alignment.bottomLeft,
            child: Container(
              margin: const EdgeInsets.all(6),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              color: const Color(0xCC1C1814),
              child: Text(
                asset.durationLabel.isEmpty
                    ? (Localizations.of<AppLocalizations>(context, AppLocalizations)?.videoBadge ?? 'Video')
                    : asset.durationLabel,
                style: const TextStyle(color: DeskColors.paper, fontSize: 10, letterSpacing: 0.4),
              ),
            ),
          ),
      ],
    );
  }
}

class _Fallback extends StatelessWidget {
  final MediaAsset asset;
  const _Fallback({required this.asset});

  @override
  Widget build(BuildContext context) {
    final hue = (unitHash(asset.id) * 40 + 18).round();
    final wash = HSLColor.fromAHSL(1, hue.toDouble(), 0.28, 0.42).toColor();
    final deep = HSLColor.fromAHSL(1, (hue + 12).toDouble(), 0.22, 0.24).toColor();
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [wash, deep],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            asset.fileName,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: DeskColors.paper, fontSize: 11, height: 1.3),
          ),
        ),
      ),
    );
  }
}
