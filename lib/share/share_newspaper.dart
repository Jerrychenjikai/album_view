part of 'share_card.dart';

/// Christmas Newspaper share template (`newspaper`).
///
/// Places 1–3 photos straight and borderless inside the center photo frame:
/// - 1 photo: fills the frame
/// - 2 photos: side by side (left / right)
/// - 3 photos: 2 stacked on the left, 1 full-height on the right
///
/// When modifying this template's frame bounds or slot geometry, keep Live Photo
/// composition in sync across:
/// - `lib/share/share_layout_slots.dart` (`_newspaperPhotoSlots`)
/// - `lib/share/share_live_layers.dart` (`composeShareCardLayers`)
/// - `ios/Runner/AppDelegate.swift` (`LivePhotoComposer`)
/// - `android/app/src/main/kotlin/com/JikaiChen/album_viewer/LivePhotoComposer.kt`
const _newspaperStyle = _Style(
  asset: 'assets/share_newspaper.jpg',
  saturate: 0.0,
  frame: Color(0xFFFFFFFF),
  ink: Color(0xFF1E1C1A),
  pins: false,
  newspaper: true,
  layouts: [],
);

/// Normalized interior bounds of the double-bordered center photo frame in
/// `assets/share_newspaper.jpg` (`2592x3456`, 3:4).
const double _newspaperFrameLeft = 0.2442;
const double _newspaperFrameTop = 0.2839;
const double _newspaperFrameRight = 0.7558;
const double _newspaperFrameBottom = 0.5833;
const double _newspaperFrameInset = 0.004;
const double _newspaperPhotoGap = 0.006;

/// Returns the pixel rectangles for [count] (`1..3`) photos inside the center
/// newspaper frame on a canvas of size ([cw], [ch]).
List<Rect> _newspaperPhotoRects(double cw, double ch, int count) {
  final n = count.clamp(0, 3);
  if (n <= 0) return const [];
  final inset = cw * _newspaperFrameInset;
  final gap = cw * _newspaperPhotoGap;
  final area = Rect.fromLTRB(
    cw * _newspaperFrameLeft + inset,
    ch * _newspaperFrameTop + inset,
    cw * _newspaperFrameRight - inset,
    ch * _newspaperFrameBottom - inset,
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

void _paintNewspaperPhoto(Canvas canvas, ui.Image photo, Rect rect, _Style style) {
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

void _paintNewspaper(Canvas canvas, double cw, double ch, List<ui.Image> photos, _Style style) {
  final rects = _newspaperPhotoRects(cw, ch, photos.length);
  for (var i = 0; i < rects.length; i++) {
    _paintNewspaperPhoto(canvas, photos[i], rects[i], style);
  }
}
