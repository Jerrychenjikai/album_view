import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../share/share_card.dart';
import '../theme/app_theme.dart';

/// Vertically scrollable gallery of share template categories, where each
/// category is a horizontally scrollable row of low-resolution template
/// thumbnails (like Apple Music's Home shelves).
///
/// Off-screen categories and cards are not mounted (`cacheExtent: 0`), and
/// each mounted card reports its visibility via [onVisibleChanged] so the
/// parent only renders thumbnails for currently visible templates.
class ShareTemplateGallery extends StatelessWidget {
  final List<ShareTemplateGroup> groups;
  final Map<String, ({int gen, Uint8List bytes})> thumbCards;
  final EdgeInsets horizontalPadding;
  final void Function(String styleId, bool visible) onVisibleChanged;
  final void Function(int categoryIndex, int styleIndex) onSelectTemplate;

  const ShareTemplateGallery({
    super.key,
    required this.groups,
    required this.thumbCards,
    required this.horizontalPadding,
    required this.onVisibleChanged,
    required this.onSelectTemplate,
  });

  static const double _cardHeight = 148.0;
  static const double _labelHeight = 24.0;
  static const double _cardGap = 12.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView.builder(
      key: const ValueKey('share-template-gallery'),
      cacheExtent: 0,
      addAutomaticKeepAlives: false,
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      itemCount: groups.length,
      itemBuilder: (context, categoryIndex) {
        final group = groups[categoryIndex];
        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16 + horizontalPadding.left,
                  4,
                  16 + horizontalPadding.right,
                  10,
                ),
                child: Text(
                  group.category.localizedLabel(l10n),
                  style: const TextStyle(
                    color: DeskColors.paper,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              SizedBox(
                height: _cardHeight + _labelHeight,
                child: ListView.builder(
                  key: ValueKey('share-category-row-${group.category.name}'),
                  scrollDirection: Axis.horizontal,
                  cacheExtent: 0,
                  addAutomaticKeepAlives: false,
                  padding: EdgeInsets.only(
                    left: 16 + horizontalPadding.left,
                    right: 16 + horizontalPadding.right,
                  ),
                  itemCount: group.styles.length,
                  itemBuilder: (context, styleIndex) {
                    final style = group.styles[styleIndex];
                    return Padding(
                      padding: EdgeInsets.only(
                        right: styleIndex < group.styles.length - 1 ? _cardGap : 0,
                      ),
                      child: _ShareTemplateGalleryCard(
                        key: ValueKey('share-gallery-card-${style.id}'),
                        style: style,
                        cardHeight: _cardHeight,
                        thumbBytes: thumbCards[style.id]?.bytes,
                        onVisibleChanged: onVisibleChanged,
                        onTap: () => onSelectTemplate(categoryIndex, styleIndex),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ShareTemplateGalleryCard extends StatefulWidget {
  final ShareStyle style;
  final double cardHeight;
  final Uint8List? thumbBytes;
  final void Function(String styleId, bool visible) onVisibleChanged;
  final VoidCallback onTap;

  const _ShareTemplateGalleryCard({
    super.key,
    required this.style,
    required this.cardHeight,
    required this.thumbBytes,
    required this.onVisibleChanged,
    required this.onTap,
  });

  @override
  State<_ShareTemplateGalleryCard> createState() => _ShareTemplateGalleryCardState();
}

class _ShareTemplateGalleryCardState extends State<_ShareTemplateGalleryCard> {
  @override
  void initState() {
    super.initState();
    widget.onVisibleChanged(widget.style.id, true);
  }

  @override
  void didUpdateWidget(_ShareTemplateGalleryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.style.id != widget.style.id) {
      oldWidget.onVisibleChanged(oldWidget.style.id, false);
      widget.onVisibleChanged(widget.style.id, true);
    }
  }

  @override
  void dispose() {
    widget.onVisibleChanged(widget.style.id, false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cardWidth = widget.cardHeight * widget.style.aspectRatio;
    final bytes = widget.thumbBytes;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: SizedBox(
        width: cardWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: cardWidth,
              height: widget.cardHeight,
              decoration: BoxDecoration(
                color: DeskColors.raised,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: DeskColors.line, width: 0.8),
              ),
              clipBehavior: Clip.antiAlias,
              child: bytes != null && bytes.isNotEmpty
                  ? Image.memory(
                      bytes,
                      key: ValueKey('share-gallery-thumb-${widget.style.id}'),
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    )
                  : Center(
                      child: Text(
                        l10n.shareComposing,
                        style: const TextStyle(color: DeskColors.muted, fontSize: 11),
                      ),
                    ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.style.localizedLabel(l10n),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: DeskColors.paper,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
