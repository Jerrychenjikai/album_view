import 'dart:io';
import 'dart:typed_data';

import 'package:album_viewer/l10n/app_localizations.dart';
import 'package:album_viewer/loaders/motion_photo.dart';
import 'package:album_viewer/models/media_asset.dart';
import 'package:album_viewer/share/share_card.dart';
import 'package:album_viewer/share/share_live_photo_composer.dart';
import 'package:album_viewer/ui/preview/image_preview_stage.dart';
import 'package:album_viewer/ui/preview/zoomed_media_view.dart';
import 'package:album_viewer/ui/share_sheet.dart';
import 'package:album_viewer/ui/video_playback.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

Uint8List _sampleJpeg() {
  final image = img.Image(width: 96, height: 72);
  img.fill(image, color: img.ColorRgb8(80, 120, 160));
  return Uint8List.fromList(img.encodeJpg(image, quality: 85));
}

Uint8List _fakeMp4() {
  final builder = BytesBuilder();
  builder.add([
    0x00, 0x00, 0x00, 0x18,
    0x66, 0x74, 0x79, 0x70, // ftyp
    0x6D, 0x70, 0x34, 0x32,
    0x00, 0x00, 0x00, 0x00,
    0x6D, 0x70, 0x34, 0x32,
    0x69, 0x73, 0x6F, 0x6D,
  ]);
  builder.add(List<int>.filled(64, 0xCD));
  return builder.toBytes();
}

Widget _wrap(Widget child) {
  return MediaQuery(
    data: const MediaQueryData(size: Size(800, 600), disableAnimations: true),
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Scaffold(body: child),
    ),
  );
}

List<MediaAsset> _threeItems() {
  final thumb = _sampleJpeg();
  return [
    MediaAsset(
      id: 'live-1',
      filePath: '/photos/live1.jpg',
      fileName: 'live1.jpg',
      kind: MediaKind.image,
      createdAt: DateTime(2024, 6, 2, 10, 0),
      thumbnailBytes: thumb,
    ),
    MediaAsset(
      id: 'still-2',
      filePath: '/photos/still2.jpg',
      fileName: 'still2.jpg',
      kind: MediaKind.image,
      createdAt: DateTime(2024, 6, 2, 10, 5),
      thumbnailBytes: thumb,
    ),
    MediaAsset(
      id: 'live-3',
      filePath: '/photos/live3.jpg',
      fileName: 'live3.jpg',
      kind: MediaKind.image,
      createdAt: DateTime(2024, 6, 2, 10, 10),
      thumbnailBytes: thumb,
    ),
  ];
}

void main() {
  test('sharePhotoSlots returns valid normalized windows for all styles and 1..3 photos', () {
    for (final style in shareStyles) {
      for (var count = 1; count <= 3; count++) {
        final slots = sharePhotoSlots(styleId: style.id, photoCount: count);
        expect(slots.length, count, reason: 'Expected $count slots for ${style.id}');
        final indices = slots.map((s) => s.photoIndex).toSet();
        expect(indices, Set<int>.from(List.generate(count, (i) => i)));
        for (final slot in slots) {
          expect(slot.centerX, inInclusiveRange(0.0, 1.0));
          expect(slot.centerY, inInclusiveRange(0.0, 1.0));
          expect(slot.width, greaterThan(0.05));
          expect(slot.height, greaterThan(0.05));
          expect(slot.quad.length, 4, reason: 'Every template slot must expose a 4-corner quad (${style.id})');
          expect(slot.toMap()['quad'], isA<List<Object?>>());
          if (style.id == 'newspaper') {
            expect(slot.rotation, 0);
            expect(slot.cornerRadius, 0);
            expect(slot.grayscale, isTrue);
            expect(slot.toMap()['grayscale'], isTrue);
          } else {
            expect(slot.grayscale, isFalse);
          }
        }
      }
    }
    // Verify newspaper & collage 2-photo side-by-side and 3-photo (2 left stacked, 1 right full-height).
    for (final id in ['newspaper', 'collage']) {
      final two = sharePhotoSlots(styleId: id, photoCount: 2);
      expect(two[0].centerX, lessThan(two[1].centerX), reason: '$id 2-photo left/right');
      expect(two[0].centerY, closeTo(two[1].centerY, 1e-6), reason: '$id 2-photo aligned Y');
      expect(two[0].height, closeTo(two[1].height, 1e-6), reason: '$id 2-photo equal height');

      final three = sharePhotoSlots(styleId: id, photoCount: 3);
      expect(three[0].centerX, closeTo(three[1].centerX, 1e-6), reason: '$id 3-photo left column');
      expect(three[0].centerY, lessThan(three[1].centerY), reason: '$id 3-photo top/bottom');
      expect(three[2].centerX, greaterThan(three[0].centerX), reason: '$id 3-photo right column');
      expect(three[2].height, greaterThan(three[0].height * 1.9), reason: '$id 3-photo right full height');
    }
  });

  testWidgets('composeShareCardLayers splits base and transparent foreground overlays and updates on font change', (
    tester,
  ) async {
    final photo = _sampleJpeg();
    await tester.runAsync(() async {
      final standardLayers = await composeShareCardLayers(
        [photo, photo, photo],
        livePhotoIndices: const {0, 2},
        styleId: 'desk',
        watermark: 'LightTable',
        photoDates: [DateTime(2024, 12, 25), DateTime(2024, 6, 2), DateTime(2024, 6, 3)],
        captionFont: ShareCaptionFont.standard,
        maxDimension: 480,
      );
      expect(standardLayers.basePng, isNotEmpty);
      expect(standardLayers.liveLayers.length, 2);
      // zOrder for 3-photo desk is [0, 2, 1], so live slot 0 precedes live slot 2.
      expect(standardLayers.liveLayers.map((l) => l.slot.photoIndex).toList(), [0, 2]);
      for (final layer in standardLayers.liveLayers) {
        final decoded = img.decodePng(layer.overlayPng);
        expect(decoded, isNotNull);
        // Overlay PNG must contain transparent pixels (video shows through) and opaque pixels (borders/stickers/upper card).
        var hasTransparent = false;
        var hasOpaque = false;
        for (var y = 0; y < decoded!.height; y += 6) {
          for (var x = 0; x < decoded.width; x += 6) {
            final a = decoded.getPixel(x, y).a;
            if (a == 0) hasTransparent = true;
            if (a > 200) hasOpaque = true;
          }
        }
        expect(hasTransparent, isTrue, reason: 'Expected transparent video cutout in overlay PNG');
        expect(hasOpaque, isTrue, reason: 'Expected opaque border/sticker/upper-card pixels in overlay PNG');
      }

      // Changing captionFont re-renders different overlay PNGs (upper Polaroid caption changed).
      final handwrittenLayers = await composeShareCardLayers(
        [photo, photo, photo],
        livePhotoIndices: const {0, 2},
        styleId: 'desk',
        watermark: 'LightTable',
        photoDates: [DateTime(2024, 12, 25), DateTime(2024, 6, 2), DateTime(2024, 6, 3)],
        captionFont: ShareCaptionFont.yrdzst,
        maxDimension: 480,
      );
      expect(
        listEquals(standardLayers.liveLayers[1].overlayPng, handwrittenLayers.liveLayers[1].overlayPng),
        isFalse,
      );
    });
  });

  test('packAndroidMotionPhoto produces a valid Motion Photo JPEG recognized by probeMotionPhoto', () async {
    final jpeg = _sampleJpeg();
    final mp4 = _fakeMp4();
    final packed = packAndroidMotionPhoto(jpeg, mp4);

    final dir = await Directory.systemTemp.createTemp('pack_motion_test_');
    try {
      final file = File('${dir.path}/packed.jpg');
      await file.writeAsBytes(packed);
      final span = await probeMotionPhoto(file);
      expect(span, isNotNull);
      expect(span!.length, mp4.length);
      expect(span.offset, packed.length - mp4.length);
    } finally {
      await dir.delete(recursive: true);
    }
  });

  testWidgets(
    'mobile ShareSheet plays all picked Live Photos simultaneously on tap and exports Live Photo',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
      final players = <_FakeShareVideoPlayback>[];
      List<ShareLivePhotoSlotInput>? exportedSlots;
      final tempDir = Directory.systemTemp.createTempSync('share_live_export_test_');
      const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        pathProviderChannel,
        (call) async {
          if (call.method == 'getTemporaryDirectory') return tempDir.path;
          return null;
        },
      );
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(pathProviderChannel, null);
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      var liveCheckCalls = 0;
      await tester.runAsync(() async {
        await tester.pumpWidget(
          _wrap(
            ShareSheet(
              items: _threeItems(),
              resolveOriginal: (_) async => null,
              onNeedThumbs: (_) {},
              onClose: () {},
              checkLivePhoto: (asset) async {
                liveCheckCalls++;
                return asset.id == 'live-1' || asset.id == 'live-3';
              },
              resolveLivePhotoVideo: (asset) async => '/tmp/${asset.id}.mov',
              videoPlaybackFactory: () {
                final p = _FakeShareVideoPlayback();
                players.add(p);
                return p;
              },
              onExportLivePhoto: ({required stillPath, required slots, shareOrigin}) async {
                exportedSlots = slots;
                return true;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
      });

      // In template gallery mode, picking Live Photos does NOT check or render Live Photos.
      expect(find.byType(LivePhotoBadge), findsNothing);

      // Pick all 3 photos from the bottom thumbnail strip (live-1, still-2, live-3).
      await tester.tapAt(const Offset(12 + 29, 600 - 12 - 38));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(12 + 66 + 29, 600 - 12 - 38));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(12 + 132 + 29, 600 - 12 - 38));
      await tester.pumpAndSettle();

      expect(liveCheckCalls, 0);
      expect(find.byType(LivePhotoBadge), findsNothing);
      expect(players, isEmpty);

      // Enter detail preview mode by tapping the desk template card.
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('share-gallery-card-desk')));
        await tester.pumpAndSettle();
        for (var i = 0; i < 30; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
          if (find.byKey(const ValueKey('share-thumb-desk')).evaluate().isNotEmpty &&
              find.byType(LivePhotoBadge).evaluate().isNotEmpty) {
            break;
          }
        }
      });

      // At least one picked photo is a Live Photo -> LIVE badge appears in detail preview.
      expect(liveCheckCalls, greaterThan(0));
      expect(find.byType(LivePhotoBadge), findsOneWidget);
      expect(players, isEmpty);

      // Single-tap on the share preview card plays BOTH Live Photos simultaneously.
      final stageCenter = tester.getCenter(find.byType(ImagePreviewStage));
      await tester.tapAt(stageCenter);
      await tester.pump(ImagePreviewStage.doubleTapTimeout + const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(players.length, 2);
      expect(players.map((p) => p.initializedPath).toSet(), {'/tmp/live-1.mov', '/tmp/live-3.mov'});
      expect(players.every((p) => p.playing), isTrue);

      // Single-tap again pauses both Live Photos.
      await tester.tapAt(stageCenter);
      await tester.pump(ImagePreviewStage.doubleTapTimeout + const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(players.every((p) => !p.playing), isTrue);

      // Tapping Export exports a Live Photo with the 2 Live Photo slots (both with audio enabled).
      await tester.runAsync(() async {
        await tester.tap(find.text('Export'));
        for (var i = 0; i < 40; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
          if (exportedSlots != null) break;
        }
      });
      expect(exportedSlots, isNotNull);
      expect(exportedSlots!.length, 2);
      expect(exportedSlots!.map((s) => s.videoPath).toSet(), {'/tmp/live-1.mov', '/tmp/live-3.mov'});
      expect(exportedSlots!.every((s) => s.includeAudio), isTrue);
      expect(exportedSlots!.every((s) => s.overlayPngPath != null && File(s.overlayPngPath!).existsSync()), isTrue);

      // Open Settings -> "Share as Live Photo" submenu: only Photo 1 and Photo 3 appear (not still Photo 2).
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Share as Live Photo'), findsOneWidget);
      await tester.tap(find.text('Share as Live Photo'));
      await tester.pumpAndSettle();

      expect(find.text('Photo 1'), findsOneWidget);
      expect(find.text('Photo 2'), findsNothing);
      expect(find.text('Photo 3'), findsOneWidget);
      expect(find.text('Include Live Photo'), findsNWidgets(2));
      expect(find.text('Include Sound'), findsNWidgets(2));

      // Uncheck "Include Sound" for Photo 1 -> mutes live-1 player.
      await tester.tap(find.text('Include Sound').first);
      await tester.pumpAndSettle();
      final live1Player = players.firstWhere((p) => p.initializedPath == '/tmp/live-1.mov');
      final live3Player = players.firstWhere((p) => p.initializedPath == '/tmp/live-3.mov');
      expect(live1Player.volume, 0.0);
      expect(live3Player.volume, 1.0);

      // Uncheck "Include Live Photo" for Photo 1 -> Photo 1's "Include Sound" becomes disabled (greyed out).
      await tester.tap(find.text('Include Live Photo').first);
      await tester.pumpAndSettle();
      final soundBoxes = find.ancestor(of: find.text('Include Sound'), matching: find.byType(CheckboxMenuButton));
      expect(tester.widget<CheckboxMenuButton>(soundBoxes.at(0)).onChanged, isNull);
      expect(tester.widget<CheckboxMenuButton>(soundBoxes.at(1)).onChanged, isNotNull);
      // Photo 3 is still enabled, so LIVE badge remains visible.
      expect(find.byType(LivePhotoBadge), findsOneWidget);

      // Uncheck "Include Live Photo" for Photo 3 as well -> all disabled -> falls back to static photo.
      await tester.tap(find.text('Include Live Photo').last);
      await tester.pumpAndSettle();
      expect(find.byType(LivePhotoBadge), findsNothing);
      expect(players.every((p) => p.disposed), isTrue);
    },
  );
}

class _FakeShareVideoPlayback extends VideoPlayback {
  bool _initialized = false;
  bool _playing = false;
  bool _disposed = false;
  double volume = 1.0;
  String? initializedPath;

  bool get disposed => _disposed;

  @override
  bool get initialized => _initialized;

  @override
  bool get playing => _playing;

  @override
  bool get loading => false;

  @override
  String? get error => null;

  @override
  Duration get position => Duration.zero;

  @override
  Duration get duration => const Duration(seconds: 2);

  @override
  double get aspectRatio => 4 / 3;

  @override
  Future<void> initialize(String path) async {
    initializedPath = path;
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> play() async {
    _playing = true;
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    _playing = false;
    notifyListeners();
  }

  @override
  Future<void> seekTo(Duration position) async {}

  @override
  Future<void> setVolume(double value) async {
    volume = value;
  }

  @override
  Widget buildView(BuildContext context) => const ColoredBox(color: Colors.black);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
