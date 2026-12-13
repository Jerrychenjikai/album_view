import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/holiday.dart';
import '../../models/media_asset.dart';
import '../../theme/app_theme.dart';
import '../../timeline/time_resolution.dart';
import '../holiday_sticker.dart';
import 'media_still.dart';

/// Formats the short date/time caption printed on the front of a Polaroid card.
String polaroidFrontCaption(BuildContext context, MediaAsset asset) {
  final local = asset.createdAt.toLocal();
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  final locale = Localizations.localeOf(context);
  if (locale.languageCode == 'zh') {
    return '${local.month}月${local.day}日  $hh:$mm';
  }
  return '${enMonthDay(local)}  $hh:$mm';
}

/// Formats the localized city name printed on the front of a Polaroid card,
/// or returns null when the asset has no location.
String? polaroidFrontLocation(BuildContext context, MediaAsset asset) {
  final city = asset.gps?.cityName;
  if (city == null || city.isEmpty) return null;
  return localizeCityName(city, Localizations.localeOf(context).languageCode);
}

/// Snaps a horizontal grid [offset] to the adjacent photo edge along [delta].
double snapPhotoEdge(double offset, double stride, double max, {double delta = 0}) {
  if (stride <= 1 || max <= 0) return 0;
  final clampedOffset = offset.clamp(0.0, max);
  final index = (clampedOffset / stride).floor();
  final lower = (index * stride).clamp(0.0, max);
  final upper = ((index + 1) * stride).clamp(0.0, max);
  final span = upper - lower;
  if (span <= 0) return lower;
  if (delta > 0) {
    return (clampedOffset - lower) > 1e-9 ? upper : lower;
  }
  if (delta < 0) {
    return (upper - clampedOffset) > 1e-9 ? lower : upper;
  }
  return (clampedOffset - lower) <= (upper - clampedOffset) ? lower : upper;
}

/// Returns whether the grid card at [index] is within the render window.
bool showGridCard(
  int index,
  int rows,
  double stride,
  double cardW,
  double startInset,
  double offset,
  double width,
  double t,
) {
  final col = index ~/ rows;
  final x = startInset + col * stride + cardW / 2 - offset;
  final onScreen = x > -cardW * 1.4 && x < width + cardW * 1.4;
  if (onScreen) return true;
  return t < 0.98 && index < rows * 6;
}

/// Builds a positioned, animated Polaroid card in the batch preview grid.
Widget buildPlacedPolaroidCard({
  required BuildContext context,
  required int index,
  required int rows,
  required double stride,
  required double cardW,
  required double cardH,
  required double gap,
  required double gridH,
  required double startInset,
  required double offset,
  required double topInset,
  required double bottomInset,
  required double dismissDy,
  required int count,
  required List<MediaAsset> page,
  required Offset origin,
  required double t,
  required BoxConstraints constraints,
  required bool isZoomed,
  required bool hasZoom,
  required double popValue,
  required GlobalKey cardKey,
  required GlobalKey locateKey,
  required bool flipped,
  required String locateLabel,
  required Holiday? holiday,
}) {
  final asset = page[index];
  final col = index ~/ rows;
  final row = index % rows;
  final usable = constraints.maxHeight - topInset - bottomInset;
  final target = Offset(
    startInset + col * stride + cardW / 2 - offset,
    topInset + (usable - gridH) / 2 + row * (cardH + gap) + cardH / 2 + dismissDy,
  );
  final depth = math.min(3, math.max(0, count - 1 - index));
  final fan = Offset(depth == 0 ? 0 : -depth * 7.0, depth * 5.0);
  final center = Offset.lerp(origin + fan, target, t)!;
  final w = 142 + (cardW - 142) * t;
  final h = 172 + (cardH - 172) * t;
  final fade = ((t - 0.02) / 0.4).clamp(0.0, 1.0).toDouble();
  final popped = isZoomed ? (1 - Curves.easeOutCubic.transform(popValue.clamp(0.0, 1.0))) : 1.0;
  return Positioned(
    left: center.dx - w / 2,
    top: center.dy - h / 2,
    width: w,
    height: h,
    child: IgnorePointer(
      ignoring: fade < 0.04 || hasZoom,
      child: Opacity(
        opacity: fade * popped,
        child: SizedBox(
          key: cardKey,
          width: w,
          height: h,
          child: PolaroidCard(
            asset: asset,
            flipped: flipped,
            caption: polaroidFrontCaption(context, asset),
            location: polaroidFrontLocation(context, asset),
            locateLabel: locateLabel,
            locateKey: locateKey,
            holiday: holiday,
          ),
        ),
      ),
    ),
  );
}

/// Flippable Polaroid print shown on the batch preview light table.
class PolaroidCard extends StatelessWidget {
  final MediaAsset asset;
  final bool flipped;
  final String caption;
  final String? location;
  final String locateLabel;
  final GlobalKey locateKey;
  final Holiday? holiday;

  const PolaroidCard({
    super.key,
    required this.asset,
    required this.flipped,
    required this.caption,
    this.location,
    required this.locateLabel,
    required this.locateKey,
    this.holiday,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return _Flip(
      flipped: flipped,
      duration: reduce ? Duration.zero : const Duration(milliseconds: 520),
      front: _Face(asset: asset, caption: caption, location: location, holiday: holiday),
      back: _Back(asset: asset, locateLabel: locateLabel, locateKey: locateKey),
    );
  }
}

class _Flip extends StatefulWidget {
  final bool flipped;
  final Duration duration;
  final Widget front;
  final Widget back;

  const _Flip({
    required this.flipped,
    required this.duration,
    required this.front,
    required this.back,
  });

  @override
  State<_Flip> createState() => _FlipState();
}

class _FlipState extends State<_Flip> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: widget.duration);

  @override
  void didUpdateWidget(_Flip oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = widget.duration;
    if (widget.flipped == oldWidget.flipped) return;
    if (widget.flipped) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final angle = _controller.value * math.pi;
        final showBack = angle >= math.pi / 2;
        final face = showBack
            ? Transform(alignment: Alignment.center, transform: Matrix4.rotationY(math.pi), child: widget.back)
            : widget.front;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(angle),
          child: face,
        );
      },
    );
  }
}

class _Face extends StatelessWidget {
  final MediaAsset asset;
  final String caption;
  final String? location;
  final Holiday? holiday;

  const _Face({required this.asset, required this.caption, this.location, this.holiday});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final card = DecoratedBox(
          decoration: BoxDecoration(
            color: DeskColors.paper,
            borderRadius: BorderRadius.circular(3),
            boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 22, offset: Offset(0, 12))],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: Column(
              children: [
                Expanded(
                  child: ClipRect(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        MediaStill(asset: asset),
                        if (asset.kind == MediaKind.video)
                          Align(
                            alignment: Alignment.bottomLeft,
                            child: Container(
                              margin: const EdgeInsets.all(6),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              color: const Color(0xCC1C1814),
                              child: Text(
                                asset.durationLabel.isEmpty
                                    ? AppLocalizations.of(context).videoBadge
                                    : asset.durationLabel,
                                style: const TextStyle(color: DeskColors.paper, fontSize: 11),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 30,
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: DeskColors.ink,
                          fontSize: 12,
                          height: 1.15,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.2,
                        ),
                      ),
                      Text(
                        location ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF6E6558),
                          fontSize: 10.5,
                          height: 1.2,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

        if (holiday == null) return card;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            card,
            HolidayStickerWidget.forPolaroid(
              holiday: holiday!,
              seed: '${asset.id}-polaroid',
              cardWidth: constraints.maxWidth,
              cardHeight: constraints.maxHeight,
            ),
          ],
        );
      },
    );
  }
}

class _Back extends StatelessWidget {
  final MediaAsset asset;
  final String locateLabel;
  final GlobalKey locateKey;

  const _Back({required this.asset, required this.locateLabel, required this.locateKey});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context);
    final local = asset.createdAt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final stamp = locale.languageCode == 'zh'
        ? '${local.year}年${local.month}月${local.day}日  $hh:$mm'
        : '${enMonthDay(local)}, ${local.year}  $hh:$mm';
    final lines = <String>[
      stamp,
      if (asset.kind == MediaKind.video)
        (asset.durationLabel.isEmpty ? l10n.videoBadge : l10n.videoDuration(asset.durationLabel)).trim(),
      asset.camera.bodyLabelOr(l10n.unknownCameraBody),
      asset.camera.lensLabelOr(l10n.unknownLens),
      asset.camera.exposureLabelOr(l10n.noExposureInfo),
      asset.resolutionLabelOr(l10n.unknown),
      asset.gps?.localizedLabel(locale.languageCode) ?? l10n.noLocation,
      asset.fileName,
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFF7F1E4),
        borderRadius: BorderRadius.circular(3),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 22, offset: Offset(0, 12))],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < lines.length; i++)
                      Padding(
                        padding: EdgeInsets.only(bottom: i == 0 ? 10 : 4),
                        child: Text(
                          lines[i],
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: i == lines.length - 1 ? DeskColors.muted : DeskColors.ink,
                            fontSize: i == 0 ? 15 : 13,
                            height: 1.3,
                            fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w500,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              key: locateKey,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: DeskColors.ink.withValues(alpha: 0.35)),
              ),
              child: Text(
                locateLabel,
                style: const TextStyle(color: DeskColors.ink, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
