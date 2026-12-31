part of 'share_card.dart';

/// Normalized geometry of one photo window inside a composed share card.
///
/// Every template defines its photo windows as 4-corner normalized
/// quadrilaterals (`quad = [tl, tr, br, bl]`, each in `0..1` card coordinates),
/// with axis/rotation metrics derived automatically from [quad].
class SharePhotoSlot {
  final int photoIndex;
  final double centerX;
  final double centerY;
  final double width;
  final double height;
  final double rotation;
  final int zOrder;
  final double cornerRadius;
  final bool grayscale;

  /// Exact 4-point normalized quadrilateral (`[tl, tr, br, bl]`, each in `0..1`
  /// card coordinates), rendered uniformly via the quad-warp algorithm across
  /// Dart, Flutter live preview, iOS, and Android.
  final List<Offset> quad;

  const SharePhotoSlot({
    required this.photoIndex,
    required this.centerX,
    required this.centerY,
    required this.width,
    required this.height,
    required this.rotation,
    required this.zOrder,
    required this.quad,
    this.cornerRadius = 0,
    this.grayscale = false,
  });

  factory SharePhotoSlot.fromTemplateSlot({
    required ShareTemplateSlot slot,
    required ShareTemplateSpec spec,
    required int zOrder,
  }) {
    final cw = spec.canvasWidth;
    final ch = spec.canvasHeight;
    final pts = [for (final pt in slot.quad) Offset(pt.dx * cw, pt.dy * ch)];
    final tl = pts[0];
    final tr = pts[1];
    final br = pts[2];
    final bl = pts[3];
    final center = (tl + tr + br + bl) / 4.0;
    final topEdge = tr - tl;
    final leftEdge = bl - tl;
    final w = (topEdge.distance + (br - bl).distance) / 2.0;
    final h = (leftEdge.distance + (br - tr).distance) / 2.0;
    final rot = math.atan2(topEdge.dy, topEdge.dx);
    return SharePhotoSlot(
      photoIndex: slot.photoIndex,
      centerX: center.dx / cw,
      centerY: center.dy / ch,
      width: w / cw,
      height: h / ch,
      rotation: rot,
      zOrder: zOrder,
      quad: slot.quad,
      cornerRadius: slot.cornerRadius,
      grayscale: spec.grayscale,
    );
  }

  Map<String, Object?> toMap() => {
        'photoIndex': photoIndex,
        'centerX': centerX,
        'centerY': centerY,
        'width': width,
        'height': height,
        'rotation': rotation,
        'zOrder': zOrder,
        'cornerRadius': cornerRadius,
        if (grayscale) 'grayscale': true,
        'quad': [
          for (final pt in quad) {'x': pt.dx, 'y': pt.dy},
        ],
      };
}

/// Computes the normalized photo window slots for [styleId] with [photoCount]
/// photos (`1..3`), read directly from [ShareTemplateSpec.layouts].
List<SharePhotoSlot> sharePhotoSlots({
  required String styleId,
  required int photoCount,
}) {
  final count = photoCount.clamp(0, 3);
  if (count <= 0) return const [];
  final spec = shareTemplateSpecById(styleId);
  if (spec == null || count > spec.layouts.length) return const [];
  final slots = spec.layouts[count - 1];
  return [
    for (var z = 0; z < slots.length; z++)
      SharePhotoSlot.fromTemplateSlot(slot: slots[z], spec: spec, zOrder: z),
  ];
}
