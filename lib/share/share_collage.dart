part of 'share_card.dart';

/// Minimalist white-background Collage share template (`collage`).
///
/// Drawn programmatically on a crisp pure-white 3:2 canvas (`3456x2304`, no
/// background image asset required). Places 1–3 photos straight and borderless
/// using the same collage layout as the newspaper center area:
/// - 1 photo: fills the frame
/// - 2 photos: side by side (left / right)
/// - 3 photos: 2 stacked on the left, 1 full-height on the right
///
/// When modifying this template's margins or slot geometry, keep Live Photo
/// composition in sync across:
/// - `lib/share/share_layout_slots.dart` (`_collagePhotoSlots`)
/// - `lib/share/share_live_layers.dart` (`composeShareCardLayers`)
/// - `ios/Runner/AppDelegate.swift` (`LivePhotoComposer`)
/// - `android/app/src/main/kotlin/com/JikaiChen/album_viewer/LivePhotoComposer.kt`
const _collageStyle = _Style(
  asset: '',
  saturate: 1.0,
  frame: Color(0xFFFFFFFF),
  ink: Color(0xFF7A7670),
  pins: false,
  collage: true,
  layouts: [],
);

const double _collageW = 3456;
const double _collageH = 2304;
const Color _collagePaper = Color(0xFFFFFFFF);
const double _collageMarginFrac = 0.032;
const double _collageBottomFrac = 0.068;
const double _collageGapFrac = 0.014;

/// Returns the pixel rectangles for [count] (`1..3`) photos on the white
/// collage canvas of size ([cw], [ch]).
List<Rect> _collagePhotoRects(double cw, double ch, int count) {
  final n = count.clamp(0, 3);
  if (n <= 0) return const [];
  final margin = cw * _collageMarginFrac;
  final bottomMargin = ch * _collageBottomFrac;
  final gap = cw * _collageGapFrac;
  final area = Rect.fromLTRB(
    margin,
    margin,
    cw - margin,
    ch - bottomMargin,
  );
  if (n == 1) {
    return [area];
  }
  final colW = (area.width - gap) / 2;
  if (n == 2) {
    return [
      Rect.fromLTWH(area.left, area.top, colW, area.height),
      Rect.fromLTWH(area.left + colW + gap, area.top, colW, area.height),
    ];
  }
  final rowH = (area.height - gap) / 2;
  return [
    Rect.fromLTWH(area.left, area.top, colW, rowH),
    Rect.fromLTWH(area.left, area.top + rowH + gap, colW, rowH),
    Rect.fromLTWH(area.left + colW + gap, area.top, colW, area.height),
  ];
}

void _paintCollagePhoto(Canvas canvas, ui.Image photo, Rect rect, _Style style) {
  canvas.save();
  canvas.clipRect(rect);
  final scale = math.max(rect.width / photo.width, rect.height / photo.height);
  final dest = Rect.fromCenter(
    center: rect.center,
    width: photo.width * scale,
    height: photo.height * scale,
  );
  canvas.drawImageRect(
    photo,
    Rect.fromLTWH(0, 0, photo.width.toDouble(), photo.height.toDouble()),
    dest,
    Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = ColorFilter.matrix(_saturation(style.saturate)),
  );
  canvas.restore();
}

void _paintCollageWatermark(Canvas canvas, double cw, double ch, _Style style, String watermark) {
  if (watermark.isEmpty) return;
  final bottomMargin = ch * _collageBottomFrac;
  final size = (bottomMargin * 0.30).clamp(24.0, 52.0);
  final painter = TextPainter(
    text: TextSpan(
      text: watermark,
      style: TextStyle(
        color: style.ink,
        fontSize: size,
        fontWeight: FontWeight.w500,
        letterSpacing: size * 0.08,
      ),
    ),
    textDirection: TextDirection.ltr,
  );
  painter.layout();
  painter.paint(
    canvas,
    Offset((cw - painter.width) / 2, ch - bottomMargin / 2 - painter.height / 2),
  );
}

void _paintCollage(Canvas canvas, double cw, double ch, List<ui.Image> photos, _Style style, String watermark) {
  canvas.drawRect(Rect.fromLTWH(0, 0, cw, ch), Paint()..color = _collagePaper);
  final rects = _collagePhotoRects(cw, ch, photos.length);
  for (var i = 0; i < rects.length; i++) {
    _paintCollagePhoto(canvas, photos[i], rects[i], style);
  }
  if (photos.isNotEmpty) {
    _paintCollageWatermark(canvas, cw, ch, style, watermark);
  }
}
