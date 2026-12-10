import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/holiday.dart';
import '../../models/media_asset.dart';
import '../../theme/app_theme.dart';
import '../../timeline/time_resolution.dart';
import '../holiday_sticker.dart';
import 'media_still.dart';

/// Flippable Polaroid print shown on the batch preview light table.
class PolaroidCard extends StatelessWidget {
  final MediaAsset asset;
  final bool flipped;
  final String caption;
  final String locateLabel;
  final GlobalKey locateKey;
  final Holiday? holiday;

  const PolaroidCard({
    super.key,
    required this.asset,
    required this.flipped,
    required this.caption,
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
      front: _Face(asset: asset, caption: caption, holiday: holiday),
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
  final Holiday? holiday;

  const _Face({required this.asset, required this.caption, this.holiday});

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
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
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
                const SizedBox(height: 8),
                SizedBox(
                  height: 16,
                  width: double.infinity,
                  child: Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: DeskColors.ink, fontSize: 12, fontWeight: FontWeight.w600),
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
