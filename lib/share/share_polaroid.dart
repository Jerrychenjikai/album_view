part of 'share_card.dart';

/// Polaroid Camera Desk share template (`polaroid`).
///
/// Note: The first print is designed to rest on top of the camera visual and
/// does not require camera-lip occlusion during Live Photo playback.
///
/// When modifying this template's slot layout, draw order, or frame geometry,
/// keep Live Photo composition in sync across:
/// - `lib/share/share_layout_slots.dart` (`_polaroidDeskPhotoSlots`)
/// - `lib/share/share_live_layers.dart` (`_enqueuePolaroidDeskStages`)
/// - `ios/Runner/AppDelegate.swift` (`LivePhotoComposer`)
/// - `android/app/src/main/kotlin/com/JikaiChen/album_viewer/LivePhotoComposer.kt`
const _polaroidStyle = _Style(
  asset: 'assets/share_polaroid.jpg',
  saturate: 1,
  frame: Color(0xFFF7F5F0),
  ink: Color(0xFF6E675F),
  pins: false,
  layouts: [],
  pad: 0.058,
  foot: 0.19,
  polaroid: true,
);

void _paintPolaroidDesk(
  Canvas canvas,
  ui.Image back,
  List<ui.Image> photos,
  _Style style,
  String watermark, {
  List<_ShareSticker?> stickers = const [],
  List<_ShareCaption> captions = const [],
}) {
  final cw = back.width.toDouble();
  final ch = back.height.toDouble();
  final lipM = -0.3602 * (ch / 1728) / (cw / 1152);
  final lipB = 435.8 * (ch / 1728);
  const tossed = <List<_Slot>>[
    [],
    [_Slot(0.74, 0.66, 0.44, 0.08)],
    [
      _Slot(0.76, 0.50, 0.40, 0.11),
      _Slot(0.32, 0.74, 0.46, -0.07),
    ],
  ];
  final extra = photos.isEmpty ? const <_Slot>[] : tossed[photos.length - 1];
  final order = extra.length == 2 ? const [1, 0] : List<int>.generate(extra.length, (index) => index);
  for (final slotIndex in order) {
    final slot = extra[slotIndex];
    final photoIndex = slotIndex + 1;
    final sticker = photoIndex < stickers.length ? stickers[photoIndex] : null;
    final caption = photoIndex < captions.length ? captions[photoIndex] : null;
    final pw = slot.w * cw;
    final ph = pw * 1.22;
    canvas.save();
    canvas.translate(slot.x * cw, slot.y * ch);
    canvas.rotate(slot.rot);
    _paintPolaroid(
      canvas,
      pw,
      ph,
      photos[photoIndex],
      style,
      null,
      false,
      true,
      null,
      watermark,
      sticker: sticker,
      caption: caption,
    );
    canvas.restore();
  }
  if (photos.isNotEmpty) {
    final sticker = stickers.isNotEmpty ? stickers.first : null;
    final caption = captions.isNotEmpty ? captions.first : null;
    final pw = cw * 0.38;
    final ph = pw * 1.22;
    final rot = math.atan(lipM);
    final anchorX = cw * 0.25;
    final anchorY = lipM * anchorX + lipB;
    final tuck = ph * 0.042;
    final sinR = math.sin(rot);
    final cosR = math.cos(rot);
    canvas.save();
    canvas.translate(anchorX - (ph / 2 + tuck) * sinR, anchorY + (ph / 2) * cosR - tuck * cosR);
    canvas.rotate(rot);
    _paintPolaroid(
      canvas,
      pw,
      ph,
      photos.first,
      style,
      null,
      true,
      true,
      null,
      watermark,
      sticker: sticker,
      caption: caption,
      avoidTopSticker: true,
    );
    canvas.restore();
  }
}
