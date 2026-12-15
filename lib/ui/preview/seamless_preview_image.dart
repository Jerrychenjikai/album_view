import 'package:flutter/material.dart';

/// Progressive, gapless preview surface that supports seamless in-place image
/// replacement (such as upgrading a low-resolution thumbnail to full resolution,
/// or re-rendering a share card when options change) without blank flashes.
class SeamlessPreviewImage extends StatefulWidget {
  /// Logical identity of the displayed item (e.g. asset id or share style id).
  /// When [itemKey] stays the same, the last rendered base image is retained
  /// across transient `null` updates so the surface never flashes blank.
  /// When [itemKey] changes, retained state is cleared immediately.
  final Object itemKey;

  /// Optional low-resolution or base image rendered underneath.
  final ImageProvider? baseImage;

  /// Optional custom base widget (e.g. `MediaStill`), rendered underneath when
  /// [baseImage] is not provided.
  final Widget? baseChild;

  /// Optional high-resolution image layered seamlessly on top with
  /// `gaplessPlayback: true` and [FilterQuality.high].
  final ImageProvider? highResImage;

  /// Optional custom high-resolution overlay widget (e.g. a video player).
  final Widget? highResChild;

  /// Optional overlay rendered on top of both base and high-res layers (e.g. a
  /// loading indicator).
  final Widget? overlay;

  /// Fallback shown only when neither base nor high-res content is available.
  final Widget? placeholder;

  final Key? baseImageKey;
  final Key? highResImageKey;
  final BoxFit fit;
  final Decoration? decoration;

  const SeamlessPreviewImage({
    super.key,
    required this.itemKey,
    this.baseImage,
    this.baseChild,
    this.highResImage,
    this.highResChild,
    this.overlay,
    this.placeholder,
    this.baseImageKey,
    this.highResImageKey,
    this.fit = BoxFit.contain,
    this.decoration,
  });

  @override
  State<SeamlessPreviewImage> createState() => _SeamlessPreviewImageState();
}

class _SeamlessPreviewImageState extends State<SeamlessPreviewImage> {
  ImageProvider? _retainedBase;

  @override
  void initState() {
    super.initState();
    _retainedBase = widget.baseImage;
  }

  @override
  void didUpdateWidget(SeamlessPreviewImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemKey != widget.itemKey) {
      _retainedBase = widget.baseImage;
    } else if (widget.baseImage != null) {
      _retainedBase = widget.baseImage;
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveBase = widget.baseImage ?? _retainedBase;
    final hasBase = effectiveBase != null || widget.baseChild != null;
    final hasHighRes = widget.highResImage != null || widget.highResChild != null;

    Widget content;
    if (!hasBase && !hasHighRes) {
      content = widget.placeholder ?? const SizedBox.shrink();
    } else {
      content = Stack(
        fit: StackFit.expand,
        children: [
          if (effectiveBase != null)
            Image(
              key: widget.baseImageKey,
              image: effectiveBase,
              fit: widget.fit,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            )
          else if (widget.baseChild != null)
            widget.baseChild!,
          if (widget.highResImage != null)
            Image(
              key: widget.highResImageKey,
              image: widget.highResImage!,
              fit: widget.fit,
              filterQuality: FilterQuality.high,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            )
          else if (widget.highResChild != null)
            widget.highResChild!,
          if (widget.overlay != null) widget.overlay!,
        ],
      );
    }

    if (widget.decoration != null) {
      return DecoratedBox(decoration: widget.decoration!, child: content);
    }
    return content;
  }
}
