import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/media_asset.dart';
import '../share/share_card.dart';
import '../theme/app_theme.dart';
import 'preview/seamless_preview_image.dart';
import 'preview/share_live_photo_session.dart';
import 'share_template_gallery.dart';

/// Top bar for [ShareSheet] that cross-fades cleanly between the template
/// gallery header and the single-template detail preview header (with settings
/// and export actions).
class ShareSheetTopBar extends StatelessWidget {
  final EdgeInsets horizontalPadding;
  final double chromeOpacity;
  final bool inDetailPreview;
  final bool detailExiting;
  final double detailProgress;
  final ShareStyle? activeStyle;
  final int styleIndexInCategory;
  final int categoryStyleCount;
  final bool exporting;
  final bool isCustomMode;
  final bool canDeleteCustom;
  final bool confirmingDelete;
  final GlobalKey exportKey;
  final Widget settingsMenu;
  final VoidCallback onCloseSheet;
  final VoidCallback onExitDetail;
  final VoidCallback onExport;
  final VoidCallback? onDeleteCustom;

  const ShareSheetTopBar({
    super.key,
    required this.horizontalPadding,
    required this.chromeOpacity,
    required this.inDetailPreview,
    required this.detailExiting,
    required this.detailProgress,
    required this.activeStyle,
    required this.styleIndexInCategory,
    required this.categoryStyleCount,
    required this.exporting,
    this.isCustomMode = false,
    this.canDeleteCustom = false,
    this.confirmingDelete = false,
    required this.exportKey,
    required this.settingsMenu,
    required this.onCloseSheet,
    required this.onExitDetail,
    required this.onExport,
    this.onDeleteCustom,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final showGalleryBar = !inDetailPreview || detailProgress < 0.999;
    final showDetailBar = inDetailPreview && activeStyle != null && detailProgress > 0.001;
    return Opacity(
      opacity: chromeOpacity,
      child: Padding(
        padding: EdgeInsets.only(left: horizontalPadding.left, right: horizontalPadding.right),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (showGalleryBar)
              IgnorePointer(
                ignoring: inDetailPreview,
                child: Opacity(
                  opacity: (1 - detailProgress).clamp(0.0, 1.0),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: onCloseSheet,
                        child: Text(l10n.back, style: const TextStyle(color: DeskColors.paper)),
                      ),
                      Expanded(
                        child: Text(
                          l10n.shareTemplatesTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: DeskColors.paper,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 64),
                    ],
                  ),
                ),
              ),
            if (showDetailBar)
              IgnorePointer(
                ignoring: detailExiting,
                child: Opacity(
                  opacity: detailProgress.clamp(0.0, 1.0),
                  child: () {
                    final title = isCustomMode && categoryStyleCount <= 0
                        ? l10n.shareAddTemplate
                        : '${activeStyle!.localizedLabel(l10n)} · ${styleIndexInCategory + 1}/$categoryStyleCount';
                    return Row(
                      children: [
                        TextButton(
                          onPressed: onExitDetail,
                          child: Text(l10n.back, style: const TextStyle(color: DeskColors.paper)),
                        ),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: DeskColors.muted, fontSize: 13),
                          ),
                        ),
                        if (isCustomMode && onDeleteCustom != null)
                          IconButton(
                            key: const ValueKey('share-custom-delete'),
                            visualDensity: VisualDensity.compact,
                            onPressed: canDeleteCustom ? onDeleteCustom : null,
                            icon: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 160),
                              child: confirmingDelete
                                  ? Container(
                                      key: const ValueKey('share-custom-delete-confirm'),
                                      width: 26,
                                      height: 26,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFD9534F),
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.check_rounded,
                                        size: 17,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(
                                      Icons.delete_outline,
                                      key: const ValueKey('share-custom-delete-idle'),
                                      size: 20,
                                      color: canDeleteCustom
                                          ? DeskColors.muted
                                          : DeskColors.muted.withValues(alpha: 0.35),
                                    ),
                            ),
                          ),
                        settingsMenu,
                        TextButton(
                          key: exportKey,
                          onPressed: onExport,
                          child: Text(
                            exporting ? '…' : l10n.export,
                            style: const TextStyle(color: DeskColors.amber),
                          ),
                        ),
                      ],
                    );
                  }(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Floating, non-blocking hint label overlaid at the bottom of the gallery /
/// preview scroll area so content scrolls cleanly underneath it.
class ShareFloatingHint extends StatelessWidget {
  final String text;
  final bool isWarning;
  final double opacity;
  final EdgeInsets horizontalPadding;

  const ShareFloatingHint({
    super.key,
    required this.text,
    required this.isWarning,
    required this.opacity,
    required this.horizontalPadding,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 16 + horizontalPadding.left,
      right: 16 + horizontalPadding.right,
      bottom: 6,
      child: IgnorePointer(
        child: Opacity(
          opacity: opacity,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xB81A1612),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: isWarning ? const Color(0xFFE07A62) : DeskColors.muted,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Renders one card inside `ImagePreviewStage` for `ShareSheet`, interpolating
/// corner radius smoothly during hero flight to/from [ShareTemplateGallery].
class SharePreviewCard extends StatelessWidget {
  final String styleId;
  final String? itemKey;
  final bool isCurrent;
  final double popT;
  final Uint8List? thumbBytes;
  final Uint8List? previewBytes;
  final bool liveShareActive;
  final List<MediaAsset> pickedAssets;
  final ShareLivePhotoSession liveSession;
  final ShareCardLayers? liveLayers;

  const SharePreviewCard({
    super.key,
    required this.styleId,
    this.itemKey,
    required this.isCurrent,
    required this.popT,
    required this.thumbBytes,
    required this.previewBytes,
    required this.liveShareActive,
    required this.pickedAssets,
    required this.liveSession,
    required this.liveLayers,
  });

  @override
  Widget build(BuildContext context) {
    final thumb = thumbBytes;
    final preview = previewBytes;
    final placeholder = Center(
      child: Text(AppLocalizations.of(context).shareComposing, style: const TextStyle(color: DeskColors.muted)),
    );
    if (!isCurrent) {
      if (popT < 0.999) return const SizedBox.shrink();
      final neighbor = thumb ?? preview;
      return SeamlessPreviewImage(
        itemKey: 'share-neighbor-$styleId',
        baseImage: neighbor != null && neighbor.isNotEmpty ? MemoryImage(neighbor) : null,
        baseImageKey: ValueKey('share-neighbor-$styleId'),
        placeholder: placeholder,
      );
    }
    final card = SeamlessPreviewImage(
      itemKey: itemKey ?? styleId,
      baseImage: thumb != null && thumb.isNotEmpty ? MemoryImage(thumb) : null,
      baseImageKey: ValueKey('share-thumb-$styleId'),
      highResImage: preview != null && preview.isNotEmpty ? MemoryImage(preview) : null,
      highResImageKey: ValueKey('share-preview-$styleId'),
      overlay: liveShareActive && popT > 0.95
          ? ShareLivePreviewOverlay(
              styleId: styleId,
              pickedAssets: pickedAssets,
              session: liveSession,
              layers: liveLayers,
              showBadge: true,
            )
          : null,
      placeholder: placeholder,
    );
    final radius = ShareTemplateGallery.cardRadius * (1 - popT);
    if (radius <= 0.1) return card;
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: card);
  }
}
