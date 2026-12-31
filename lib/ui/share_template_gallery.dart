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
class ShareTemplateGallery extends StatefulWidget {
  final List<ShareTemplateGroup> groups;
  final Map<String, ({int gen, Uint8List bytes})> thumbCards;
  final EdgeInsets horizontalPadding;

  /// Optional style ID whose thumbnail card is currently lifted out into the
  /// detail preview stage; kept in layout (so its rect remains measurable)
  /// while hidden visually to prevent double-card ghosting during flight.
  final String? hiddenStyleId;

  final void Function(String styleId, bool visible) onVisibleChanged;
  final void Function(int categoryIndex, int styleIndex) onSelectTemplate;
  final VoidCallback? onAddCustomTemplate;

  const ShareTemplateGallery({
    super.key,
    required this.groups,
    required this.thumbCards,
    required this.horizontalPadding,
    this.hiddenStyleId,
    required this.onVisibleChanged,
    required this.onSelectTemplate,
    this.onAddCustomTemplate,
  });

  static const double cardHeight = 148.0;
  static const double cardRadius = 10.0;
  static const double _labelHeight = 24.0;
  static const double _cardGap = 12.0;

  @override
  State<ShareTemplateGallery> createState() => ShareTemplateGalleryState();
}

class ShareTemplateGalleryState extends State<ShareTemplateGallery> {
  final Map<ShareTemplateCategory, ScrollController> _rowControllers = {};
  final Map<String, GlobalKey> _thumbKeys = {};

  ScrollController _controllerFor(ShareTemplateCategory category) =>
      _rowControllers.putIfAbsent(category, ScrollController.new);

  GlobalKey _thumbKeyFor(String styleId) => _thumbKeys.putIfAbsent(styleId, GlobalKey.new);

  @override
  void dispose() {
    for (final controller in _rowControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Returns the screen rect of [styleId]'s thumbnail card in [targetBox]-local
  /// coordinates, or `null` if the card is not currently mounted/laid out.
  Rect? cardRectIn(RenderBox? targetBox, String styleId) {
    if (targetBox == null || !targetBox.hasSize) return null;
    final box = _thumbKeys[styleId]?.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final origin = targetBox.globalToLocal(box.localToGlobal(Offset.zero));
    return origin & box.size;
  }

  /// Scrolls the horizontal row for [categoryIndex] so that [styleIndex]'s
  /// card is inside the viewport (centering it when scrolled off-screen).
  /// Returns `true` if the scroll offset changed.
  bool ensureStyleVisible(int categoryIndex, int styleIndex) {
    if (categoryIndex < 0 || categoryIndex >= widget.groups.length) return false;
    final group = widget.groups[categoryIndex];
    if (styleIndex < 0 || styleIndex >= group.styles.length) return false;
    final controller = _rowControllers[group.category];
    if (controller == null || !controller.hasClients) return false;
    final pos = controller.position;
    final viewportW = pos.viewportDimension;
    final leftPad = 16.0 + widget.horizontalPadding.left;
    var cardLeft = leftPad;
    for (var i = 0; i < styleIndex; i++) {
      cardLeft += ShareTemplateGallery.cardHeight * group.styles[i].aspectRatio +
          ShareTemplateGallery._cardGap;
    }
    final cardWidth = ShareTemplateGallery.cardHeight * group.styles[styleIndex].aspectRatio;
    final cardRight = cardLeft + cardWidth;
    final visibleLeft = pos.pixels + 8;
    final visibleRight = pos.pixels + viewportW - 8;
    if (cardLeft >= visibleLeft && cardRight <= visibleRight) return false;
    final target = (cardLeft + cardWidth / 2 - viewportW / 2)
        .clamp(pos.minScrollExtent, pos.maxScrollExtent);
    if ((target - pos.pixels).abs() < 0.5) return false;
    controller.jumpTo(target);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListView.builder(
      key: const ValueKey('share-template-gallery'),
      cacheExtent: 0,
      addAutomaticKeepAlives: false,
      padding: const EdgeInsets.only(top: 4, bottom: 36),
      itemCount: widget.groups.length,
      itemBuilder: (context, categoryIndex) {
        final group = widget.groups[categoryIndex];
        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16 + widget.horizontalPadding.left,
                  4,
                  16 + widget.horizontalPadding.right,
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
                height: ShareTemplateGallery.cardHeight + ShareTemplateGallery._labelHeight,
                child: () {
                  final showAdd = group.category == ShareTemplateCategory.custom &&
                      widget.onAddCustomTemplate != null;
                  final totalCount = group.styles.length + (showAdd ? 1 : 0);
                  return ListView.builder(
                    key: ValueKey('share-category-row-${group.category.name}'),
                    controller: _controllerFor(group.category),
                    scrollDirection: Axis.horizontal,
                    cacheExtent: 0,
                    addAutomaticKeepAlives: false,
                    padding: EdgeInsets.only(
                      left: 16 + widget.horizontalPadding.left,
                      right: 16 + widget.horizontalPadding.right,
                    ),
                    itemCount: totalCount,
                    itemBuilder: (context, itemIndex) {
                      final isLast = itemIndex == totalCount - 1;
                      if (showAdd && itemIndex == group.styles.length) {
                        return _AddCustomTemplateCard(
                          cardHeight: ShareTemplateGallery.cardHeight,
                          onTap: widget.onAddCustomTemplate!,
                        );
                      }
                      final style = group.styles[itemIndex];
                      return Padding(
                        padding: EdgeInsets.only(
                          right: isLast ? 0 : ShareTemplateGallery._cardGap,
                        ),
                        child: _ShareTemplateGalleryCard(
                          key: ValueKey('share-gallery-card-${style.id}'),
                          thumbKey: _thumbKeyFor(style.id),
                          style: style,
                          cardHeight: ShareTemplateGallery.cardHeight,
                          thumbBytes: widget.thumbCards[style.id]?.bytes,
                          hidden: widget.hiddenStyleId == style.id,
                          onVisibleChanged: widget.onVisibleChanged,
                          onTap: () => widget.onSelectTemplate(categoryIndex, itemIndex),
                        ),
                      );
                    },
                  );
                }(),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ShareTemplateGalleryCard extends StatefulWidget {
  final GlobalKey thumbKey;
  final ShareStyle style;
  final double cardHeight;
  final Uint8List? thumbBytes;
  final bool hidden;
  final void Function(String styleId, bool visible) onVisibleChanged;
  final VoidCallback onTap;

  const _ShareTemplateGalleryCard({
    super.key,
    required this.thumbKey,
    required this.style,
    required this.cardHeight,
    required this.thumbBytes,
    required this.hidden,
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
            Opacity(
              opacity: widget.hidden ? 0.0 : 1.0,
              child: Container(
                key: widget.thumbKey,
                width: cardWidth,
                height: widget.cardHeight,
                decoration: BoxDecoration(
                  color: DeskColors.raised,
                  borderRadius: BorderRadius.circular(ShareTemplateGallery.cardRadius),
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
                    : const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [DeskColors.raised, Color(0xFF1E1915)],
                          ),
                        ),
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

class _AddCustomTemplateCard extends StatelessWidget {
  final double cardHeight;
  final VoidCallback onTap;

  const _AddCustomTemplateCard({required this.cardHeight, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final cardWidth = cardHeight * 1.15;
    return GestureDetector(
      key: const ValueKey('share-add-custom-template'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: cardWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: cardWidth,
              height: cardHeight,
              decoration: BoxDecoration(
                color: DeskColors.raised.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(ShareTemplateGallery.cardRadius),
                border: Border.all(color: DeskColors.amber.withValues(alpha: 0.55), width: 1.2),
              ),
              child: const Center(
                child: Icon(Icons.add_rounded, size: 36, color: DeskColors.amber),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.shareAddTemplate,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: DeskColors.amber,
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
