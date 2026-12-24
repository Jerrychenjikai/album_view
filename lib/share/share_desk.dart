part of 'share_card.dart';

/// Wood Desk share template (`desk`).
///
/// When modifying this template's slot layout, draw order, or frame geometry,
/// keep Live Photo composition in sync across:
/// - `lib/share/share_layout_slots.dart` (`_printPhotoSlots`)
/// - `lib/share/share_live_layers.dart` (`composeShareCardLayers`)
/// - `ios/Runner/AppDelegate.swift` (`LivePhotoComposer`)
/// - `android/app/src/main/kotlin/com/JikaiChen/album_viewer/LivePhotoComposer.kt`
const _deskStyle = _Style(
  asset: 'assets/share_desk.jpg',
  saturate: 0.72,
  frame: Color(0xFFB59262),
  ink: Color(0xFF4A3424),
  pins: false,
  layouts: [
    [_Slot(0.50, 0.46, 0.34, -0.035, mark: true)],
    [
      _Slot(0.36, 0.48, 0.30, -0.09),
      _Slot(0.66, 0.45, 0.30, 0.08, mark: true),
    ],
    [
      _Slot(0.30, 0.50, 0.27, -0.11),
      _Slot(0.51, 0.43, 0.30, 0.018, mark: true),
      _Slot(0.72, 0.49, 0.27, 0.10),
    ],
  ],
);
