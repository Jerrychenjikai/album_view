import 'dart:math' as math;
import 'dart:typed_data';

import 'package:album_viewer/l10n/app_localizations.dart';
import 'package:album_viewer/models/media_asset.dart';
import 'package:album_viewer/share/share_card.dart';
import 'package:album_viewer/ui/preview/image_preview_stage.dart';
import 'package:album_viewer/ui/preview/seamless_preview_image.dart';
import 'package:album_viewer/ui/share_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

Uint8List _samplePhotoBytes() {
  final image = img.Image(width: 120, height: 90);
  img.fill(image, color: img.ColorRgb8(72, 132, 186));
  return Uint8List.fromList(img.encodeJpg(image, quality: 85));
}

Widget _wrapShare(Widget child, {bool disableAnimations = true}) {
  return MediaQuery(
    data: MediaQueryData(size: const Size(800, 600), disableAnimations: disableAnimations),
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Scaffold(body: child),
    ),
  );
}

List<MediaAsset> _shareItems() => [
      MediaAsset(
        id: 'share-photo-1',
        filePath: '/photos/share1.jpg',
        fileName: 'share1.jpg',
        kind: MediaKind.image,
        createdAt: DateTime(2024, 6, 2, 10, 15),
        thumbnailBytes: _samplePhotoBytes(),
      ),
    ];

void main() {
  testWidgets('share card three-tier resolutions: low thumb, medium 1x preview, high 2x export', (tester) async {
    final photos = [_samplePhotoBytes()];
    await tester.runAsync(() async {
      for (final style in shareStyles) {
        final expectedFullW = switch (style.id) {
          'film' || 'polaroid' => 2304,
          'newspaper' => 2592,
          _ => 3456,
        };
        final expectedFullH = style.isPortrait ? 3456 : 2304;
        final expectedPreviewW = expectedFullW ~/ 2;
        final expectedPreviewH = expectedFullH ~/ 2;
        final fullBytes = await composeShareCard(
          photos,
          styleId: style.id,
          watermark: 'LightTable',
        );
        final previewBytes = await composeShareCardPreview(
          photos,
          styleId: style.id,
          watermark: 'LightTable',
        );
        final thumbBytes = await composeShareCardThumbnail(
          photos,
          styleId: style.id,
          watermark: 'LightTable',
        );
        final full = img.decodeImage(fullBytes);
        final preview = img.decodeImage(previewBytes);
        final thumb = img.decodeImage(thumbBytes);
        expect(full, isNotNull, reason: 'Expected valid full export image for ${style.id}');
        expect(preview, isNotNull, reason: 'Expected valid medium preview image for ${style.id}');
        expect(thumb, isNotNull, reason: 'Expected valid low thumbnail image for ${style.id}');

        // High (export): 2x width & 2x height (3456x2304, 2304x3456, or 2592x3456).
        expect(full!.width, expectedFullW, reason: 'Export width for ${style.id}');
        expect(full.height, expectedFullH, reason: 'Export height for ${style.id}');

        // Medium (preview): matches 1x resolution (1728x1152, 1152x1728, or 1296x1728).
        expect(preview!.width, expectedPreviewW, reason: 'Preview width for ${style.id}');
        expect(preview.height, expectedPreviewH, reason: 'Preview height for ${style.id}');

        // Low (thumbnail): bounded by shareThumbnailMaxDimension and preserves aspect ratio.
        final thumbMax = math.max(thumb!.width, thumb.height);
        expect(thumbMax, lessThanOrEqualTo(shareThumbnailMaxDimension),
            reason: 'Thumbnail for ${style.id} should be bounded by $shareThumbnailMaxDimension');
        expect(
          thumb.width / thumb.height,
          closeTo(full.width / full.height, 0.02),
          reason: 'Thumbnail for ${style.id} should preserve aspect ratio',
        );
      }
    });
  });

  final polaroidCount = shareTemplateGroups
      .firstWhere((g) => g.category == ShareTemplateCategory.polaroid)
      .styles
      .length;

  testWidgets(
    'ShareSheet opens in template gallery: categorized rows, lazy off-screen loading, sync photo updates, category-scoped preview',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
      var closed = false;
      tester.view.physicalSize = const Size(390, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.runAsync(() async {
        // Use a compact mobile portrait viewport (390x600) so horizontal rows and vertical categories overflow.
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(size: Size(390, 600), disableAnimations: true),
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              locale: const Locale('en'),
              home: Scaffold(
                body: ShareSheet(
                  items: _shareItems(),
                  resolveOriginal: (_) async => null,
                  onNeedThumbs: (_) {},
                  onClose: () => closed = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
          if (find.byKey(const ValueKey('share-gallery-thumb-desk')).evaluate().isNotEmpty &&
              find.byKey(const ValueKey('share-gallery-thumb-board')).evaluate().isNotEmpty) {
            break;
          }
        }
      });

      // Gallery mode hides Settings and Export, and shows category headers.
      expect(find.text('Templates'), findsOneWidget);
      expect(find.text('Settings'), findsNothing);
      expect(find.text('Export'), findsNothing);
      expect(find.text('Polaroid & Desk'), findsOneWidget);
      expect(find.byKey(const ValueKey('share-gallery-thumb-desk')), findsOneWidget);

      // Off-screen templates (e.g. 'polaroid' far right in row 1, and 'collage' in bottom row) are NOT mounted/loaded.
      expect(find.byKey(const ValueKey('share-gallery-card-polaroid')), findsNothing);
      expect(find.byKey(const ValueKey('share-gallery-thumb-polaroid')), findsNothing);
      expect(find.byKey(const ValueKey('share-gallery-card-collage')), findsNothing);

      // Capture current desk thumbnail bytes, then tap the photo in the bottom strip.
      final deskThumbFinder = find.byKey(const ValueKey('share-gallery-thumb-desk'));
      final beforeBytes = (tester.widget<Image>(deskThumbFinder).image as MemoryImage).bytes;
      await tester.tapAt(const Offset(12 + 29, 600 - 12 - 38));
      await tester.pump();

      // Visible gallery thumbnail updates in-place with the newly selected photo.
      await tester.runAsync(() async {
        for (var i = 0; i < 25; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
          final currentBytes = (tester.widget<Image>(deskThumbFinder).image as MemoryImage).bytes;
          if (!identical(currentBytes, beforeBytes)) break;
        }
      });
      final afterBytes = (tester.widget<Image>(deskThumbFinder).image as MemoryImage).bytes;
      expect(afterBytes, isNot(equals(beforeBytes)));
      // Off-screen templates remain unloaded after photo selection.
      expect(find.byKey(const ValueKey('share-gallery-thumb-polaroid')), findsNothing);

      // Scroll vertically to reveal the Gallery & Frames category, then tap 'gallery'.
      await tester.drag(find.byKey(const ValueKey('share-template-gallery')), const Offset(0, -220));
      await tester.pumpAndSettle();
      expect(find.text('Gallery & Frames'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('share-gallery-card-gallery')));
        await tester.pumpAndSettle();
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
          if (find.byKey(const ValueKey('share-thumb-gallery')).evaluate().isNotEmpty) break;
        }
      });

      // Detail preview mode shows Settings & Export and scopes swiping to Gallery & Frames (2 items).
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Export'), findsOneWidget);
      expect(find.textContaining('1/2'), findsOneWidget);

      // Swipe left -> switches to 'frames' (2/2).
      final swipe1 = await tester.startGesture(const Offset(300, 300), pointer: 71, kind: PointerDeviceKind.touch);
      await swipe1.moveBy(const Offset(-120, 0));
      await tester.pump();
      await swipe1.up();
      await tester.pumpAndSettle();
      expect(find.textContaining('2/2'), findsOneWidget);

      // Swipe left again at end of category -> stays on 2/2 (does not bleed into another category).
      final swipe2 = await tester.startGesture(const Offset(300, 300), pointer: 72, kind: PointerDeviceKind.touch);
      await swipe2.moveBy(const Offset(-120, 0));
      await tester.pump();
      await swipe2.up();
      await tester.pumpAndSettle();
      expect(find.textContaining('2/2'), findsOneWidget);

      // Tap Back -> returns to template gallery (does not close ShareSheet yet).
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(closed, isFalse);
      expect(find.text('Templates'), findsOneWidget);
      expect(find.text('Export'), findsNothing);

      // Tap Back again in gallery -> closes ShareSheet.
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);
    },
  );

  testWidgets(
    'ShareSheet horizontal swipe reveals preloaded neighbor thumbnail and switches styles',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        _wrapShare(
          ShareSheet(
            items: _shareItems(),
            resolveOriginal: (_) async => null,
            onNeedThumbs: (_) {},
            onClose: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('share-gallery-card-desk')));
      await tester.pumpAndSettle();
      // Wait for async thumbnail & neighbor pre-rendering to finish.
      for (var i = 0; i < 15; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
        if (find.byKey(const ValueKey('share-thumb-desk')).evaluate().isNotEmpty &&
            find.byKey(const ValueKey('share-neighbor-board')).evaluate().isNotEmpty) {
          break;
        }
      }
    });

    expect(find.textContaining('1/$polaroidCount'), findsOneWidget);
    expect(find.byKey(const ValueKey('share-thumb-desk')), findsOneWidget);
    expect(find.byKey(const ValueKey('share-neighbor-board')), findsOneWidget);

    final rightNeighborInitial =
        tester.getTopLeft(find.byKey(const ValueKey('share-neighbor-board'))).dx;
    expect(rightNeighborInitial, greaterThan(700));

    // Swiping right at index 0 rubber-bands and stays on style 1.
    final atStart = await tester.startGesture(const Offset(300, 300), pointer: 10, kind: PointerDeviceKind.touch);
    await atStart.moveBy(const Offset(100, 0));
    await tester.pump();
    await atStart.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('1/$polaroidCount'), findsOneWidget);

    // Dragging left reveals the preloaded board thumbnail moving toward center before release.
    final swipeLeft = await tester.startGesture(const Offset(500, 300), pointer: 11, kind: PointerDeviceKind.touch);
    await swipeLeft.moveBy(const Offset(-100, 0));
    await tester.pump();
    final rightNeighborMid =
        tester.getTopLeft(find.byKey(const ValueKey('share-neighbor-board'))).dx;
    expect(rightNeighborMid, lessThan(rightNeighborInitial));
    await swipeLeft.up();
    await tester.pumpAndSettle();

    // Immediately switched to style 2 (board) without waiting for full-res render.
    expect(find.textContaining('2/$polaroidCount'), findsOneWidget);
    expect(find.byKey(const ValueKey('share-thumb-board')), findsOneWidget);
    expect(find.byKey(const ValueKey('share-neighbor-desk')), findsOneWidget);

    // Short slow swipe right (< 48px) springs back and stays on style 2.
    final shortSwipe = await tester.startGesture(const Offset(300, 300), pointer: 12, kind: PointerDeviceKind.touch);
    await shortSwipe.moveBy(const Offset(24, 0));
    await tester.pump(const Duration(milliseconds: 200));
    await shortSwipe.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('2/$polaroidCount'), findsOneWidget);

    // Swipe right -> returns to style 1 (desk).
    final swipeRight = await tester.startGesture(const Offset(300, 300), pointer: 13, kind: PointerDeviceKind.touch);
    await swipeRight.moveBy(const Offset(100, 0));
    await tester.pump();
    await swipeRight.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('1/$polaroidCount'), findsOneWidget);
    expect(find.byKey(const ValueKey('share-thumb-desk')), findsOneWidget);
  });

  testWidgets('ShareSheet does not render on non-mobile platforms', (tester) async {
    try {
      for (final platform in const [TargetPlatform.macOS, TargetPlatform.windows, TargetPlatform.linux]) {
        debugDefaultTargetPlatformOverride = platform;
        await tester.pumpWidget(
          _wrapShare(
            ShareSheet(
              key: ValueKey('share-$platform'),
              items: _shareItems(),
              resolveOriginal: (_) async => null,
              onNeedThumbs: (_) {},
              onClose: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ImagePreviewStage), findsNothing, reason: 'ShareSheet should not render on $platform');
        expect(find.text('Export'), findsNothing, reason: 'ShareSheet controls should not render on $platform');
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets(
    'ShareSheet keeps previous card visible without blank flash while updating selection',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        _wrapShare(
          ShareSheet(
            items: _shareItems(),
            resolveOriginal: (_) async => null,
            onNeedThumbs: (_) {},
            onClose: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('share-gallery-card-desk')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
        if (find.byKey(const ValueKey('share-thumb-desk')).evaluate().isNotEmpty &&
            find.byKey(const ValueKey('share-neighbor-board')).evaluate().isNotEmpty) {
          break;
        }
      }
    });

    final thumbFinder = find.byKey(const ValueKey('share-thumb-desk'));
    expect(thumbFinder, findsOneWidget);
    final beforeBytes = (tester.widget<Image>(thumbFinder).image as MemoryImage).bytes;

    // Tap the photo thumbnail in the bottom strip to select it.
    final bottomStripThumb = find.byType(Image).last;
    await tester.tap(bottomStripThumb);
    await tester.pump();

    // Immediately after selection (before new render completes), the previous image
    // must remain mounted with zero disappearance / composing placeholder flash.
    expect(thumbFinder, findsOneWidget);
    expect(find.text('Composing…'), findsNothing);

    // Wait for the updated thumbnail render to finish and verify bytes were replaced in-place.
    await tester.runAsync(() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
        final currentBytes = (tester.widget<Image>(thumbFinder).image as MemoryImage).bytes;
        if (!identical(currentBytes, beforeBytes)) {
          break;
        }
      }
    });
    expect(thumbFinder, findsOneWidget);
    final afterBytes = (tester.widget<Image>(thumbFinder).image as MemoryImage).bytes;
    expect(afterBytes, isNot(equals(beforeBytes)));
  });

  Finder activeShareTransform() => find.ancestor(
        of: find.byType(SeamlessPreviewImage),
        matching: find.byWidgetPredicate((w) => w is Transform && w.transform.storage[0] > 0),
      );

  double activeShareScale(WidgetTester tester) {
    final transform = tester.widget<Transform>(activeShareTransform());
    return transform.transform.storage[0];
  }

  Offset activeShareCenter(WidgetTester tester) {
    final positioned = tester.widget<Positioned>(
      find.ancestor(of: activeShareTransform(), matching: find.byType(Positioned)).first,
    );
    return Offset(
      positioned.left! + positioned.width! / 2,
      positioned.top! + positioned.height! / 2,
    );
  }

  Future<void> pumpShareSheetReady(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        _wrapShare(
          ShareSheet(
            items: _shareItems(),
            resolveOriginal: (_) async => null,
            onNeedThumbs: (_) {},
            onClose: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('share-gallery-card-desk')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 15; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
        if (find.byKey(const ValueKey('share-thumb-desk')).evaluate().isNotEmpty &&
            find.byKey(const ValueKey('share-neighbor-board')).evaluate().isNotEmpty) {
          break;
        }
      }
    });
  }

  testWidgets(
    'ShareSheet two-finger pinch zooms and pans, and switching styles resets transform',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
    await pumpShareSheetReady(tester);

    final stageRect = tester.getRect(find.byType(ImagePreviewStage));
    expect(stageRect.left, closeTo(0, 0.5));
    expect(stageRect.right, closeTo(800, 0.5));
    final stageCenter = stageRect.center;
    final initialCenter = activeShareCenter(tester);
    expect(activeShareScale(tester), closeTo(1.0, 0.01));

    // Two-finger pinch out (100px -> 200px = 2x) + pan by (+40, +25).
    final f1 = await tester.startGesture(stageCenter - const Offset(50, 0), pointer: 21, kind: PointerDeviceKind.touch);
    final f2 = await tester.startGesture(stageCenter + const Offset(50, 0), pointer: 22, kind: PointerDeviceKind.touch);
    await tester.pump();
    await f1.moveTo(stageCenter + const Offset(-60, 25));
    await f2.moveTo(stageCenter + const Offset(140, 25));
    await tester.pump();

    expect(activeShareScale(tester), closeTo(2.0, 0.05));
    final pannedCenter = activeShareCenter(tester);
    expect(pannedCenter.dx, closeTo(initialCenter.dx + 40, 2.0));
    expect(pannedCenter.dy, closeTo(initialCenter.dy + 25, 2.0));

    // Lifting one finger and moving the remaining finger does NOT accidentally switch styles.
    await f1.up();
    await tester.pump();
    await f2.moveBy(const Offset(-120, 0));
    await tester.pump();
    await f2.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('1/$polaroidCount'), findsOneWidget);
    expect(activeShareScale(tester), closeTo(2.0, 0.05));

    // Single-finger drag left while zoomed pans toward the leftmost allowed edge (does not switch yet).
    final panToEdge = await tester.startGesture(stageCenter + const Offset(150, 0), pointer: 23, kind: PointerDeviceKind.touch);
    await panToEdge.moveBy(const Offset(-400, 0));
    await tester.pump();
    await panToEdge.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('1/$polaroidCount'), findsOneWidget);
    expect(activeShareCenter(tester).dx, lessThan(initialCenter.dx - 100));

    // Already at the leftmost allowed edge: dragging left again swipes to style 2 and resets zoom & pan.
    final swipeLeft = await tester.startGesture(stageCenter + const Offset(80, 0), pointer: 24, kind: PointerDeviceKind.touch);
    await swipeLeft.moveBy(const Offset(-120, 0));
    await tester.pump();
    await swipeLeft.up();
    await tester.pumpAndSettle();

    expect(find.textContaining('2/$polaroidCount'), findsOneWidget);
    expect(activeShareScale(tester), closeTo(1.0, 0.01));
    expect(activeShareCenter(tester).dx, closeTo(initialCenter.dx, 1.0));
    expect(activeShareCenter(tester).dy, closeTo(initialCenter.dy, 1.0));
  });

  testWidgets(
    'ShareSheet preserves zoom and pan during seamless in-place image replacement',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
    await pumpShareSheetReady(tester);

    final stageRect = tester.getRect(find.byType(ImagePreviewStage));
    expect(stageRect.left, closeTo(0, 0.5));
    expect(stageRect.right, closeTo(800, 0.5));
    final stageCenter = stageRect.center;
    final initialCenter = activeShareCenter(tester);

    // Pinch-zoom to 2x and pan by (+30, +20).
    final f1 = await tester.startGesture(stageCenter - const Offset(50, 0), pointer: 31, kind: PointerDeviceKind.touch);
    final f2 = await tester.startGesture(stageCenter + const Offset(50, 0), pointer: 32, kind: PointerDeviceKind.touch);
    await tester.pump();
    await f1.moveTo(stageCenter + const Offset(-70, 20));
    await f2.moveTo(stageCenter + const Offset(130, 20));
    await tester.pump();
    await f1.up();
    await f2.up();
    await tester.pump();

    expect(activeShareScale(tester), closeTo(2.0, 0.05));
    final thumbFinder = find.byKey(const ValueKey('share-thumb-desk'));
    final beforeBytes = (tester.widget<Image>(thumbFinder).image as MemoryImage).bytes;

    // Tap the photo in the bottom strip to trigger in-place re-render.
    await tester.tap(find.byType(Image).last);
    await tester.pump();

    // No blank flash, and zoom/pan remain intact.
    expect(thumbFinder, findsOneWidget);
    expect(find.text('Composing…'), findsNothing);
    expect(activeShareScale(tester), closeTo(2.0, 0.05));

    await tester.runAsync(() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
        final currentBytes = (tester.widget<Image>(thumbFinder).image as MemoryImage).bytes;
        if (!identical(currentBytes, beforeBytes)) {
          break;
        }
      }
    });

    final afterBytes = (tester.widget<Image>(thumbFinder).image as MemoryImage).bytes;
    expect(afterBytes, isNot(equals(beforeBytes)));
    expect(activeShareScale(tester), closeTo(2.0, 0.05));
    expect(activeShareCenter(tester).dx, closeTo(initialCenter.dx + 30, 2.0));
    expect(activeShareCenter(tester).dy, closeTo(initialCenter.dy + 20, 2.0));
  });

  testWidgets('SeamlessPreviewImage retains base image across transient null updates for same itemKey', (tester) async {
    final bytes = _samplePhotoBytes();
    final provider = MemoryImage(bytes);

    await tester.pumpWidget(
      MaterialApp(
        home: SeamlessPreviewImage(
          itemKey: 'item-a',
          baseImage: provider,
          baseImageKey: const ValueKey('base-img'),
          placeholder: const Text('Loading'),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('base-img')), findsOneWidget);
    expect(find.text('Loading'), findsNothing);

    // Transient null update for same itemKey keeps previous image mounted without placeholder flash.
    await tester.pumpWidget(
      const MaterialApp(
        home: SeamlessPreviewImage(
          itemKey: 'item-a',
          baseImage: null,
          baseImageKey: ValueKey('base-img'),
          placeholder: Text('Loading'),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('base-img')), findsOneWidget);
    expect(find.text('Loading'), findsNothing);

    // Switching to a different itemKey with null image clears retained state and shows placeholder.
    await tester.pumpWidget(
      const MaterialApp(
        home: SeamlessPreviewImage(
          itemKey: 'item-b',
          baseImage: null,
          baseImageKey: ValueKey('base-img'),
          placeholder: Text('Loading'),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('base-img')), findsNothing);
    expect(find.text('Loading'), findsOneWidget);
  });

  testWidgets(
    'ShareSheet double-tap and desktop left double-click toggle 2x zoom and reset',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
    await pumpShareSheetReady(tester);

    final stageRect = tester.getRect(find.byType(ImagePreviewStage));
    expect(stageRect.left, closeTo(0, 0.5));
    expect(stageRect.right, closeTo(800, 0.5));
    final stageCenter = stageRect.center;
    final initialCenter = activeShareCenter(tester);
    expect(activeShareScale(tester), closeTo(1.0, 0.01));

    // Touch double-tap at off-center point zooms to 2x anchored at focal point.
    final tapPos = stageCenter + const Offset(50, -20);
    await tester.tapAt(tapPos);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(tapPos);
    await tester.pumpAndSettle();

    expect(activeShareScale(tester), closeTo(2.0, 0.01));
    expect(activeShareCenter(tester).dx, closeTo(initialCenter.dx - 50, 2.0));
    expect(activeShareCenter(tester).dy, closeTo(initialCenter.dy + 20, 2.0));

    // Touch double-tap again resets zoom & pan to 1x / center.
    await tester.tapAt(tapPos);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(tapPos);
    await tester.pumpAndSettle();

    expect(activeShareScale(tester), closeTo(1.0, 0.01));
    expect(activeShareCenter(tester).dx, closeTo(initialCenter.dx, 1.0));
    expect(activeShareCenter(tester).dy, closeTo(initialCenter.dy, 1.0));

    // Desktop left mouse button double-click zooms to 2x, then resets to 1x.
    final click1 = await tester.startGesture(
      stageCenter,
      pointer: 51,
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    await click1.up();
    await tester.pump(const Duration(milliseconds: 60));
    final click2 = await tester.startGesture(
      stageCenter,
      pointer: 52,
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    await click2.up();
    await tester.pumpAndSettle();
    expect(activeShareScale(tester), closeTo(2.0, 0.01));

    final click3 = await tester.startGesture(
      stageCenter,
      pointer: 53,
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    await click3.up();
    await tester.pump(const Duration(milliseconds: 60));
    final click4 = await tester.startGesture(
      stageCenter,
      pointer: 54,
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    await click4.up();
    await tester.pumpAndSettle();
    expect(activeShareScale(tester), closeTo(1.0, 0.01));
  });

  testWidgets(
    'ShareSheet swipe down in detail preview returns to template gallery',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
    var closed = false;
    await tester.runAsync(() async {
      await tester.pumpWidget(
        _wrapShare(
          ShareSheet(
            items: _shareItems(),
            resolveOriginal: (_) async => null,
            onNeedThumbs: (_) {},
            onClose: () => closed = true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('share-gallery-card-desk')));
      await tester.pumpAndSettle();
    });

    final stageCenter = tester.getCenter(find.byType(ImagePreviewStage));
    final shortDown = await tester.startGesture(stageCenter, pointer: 61, kind: PointerDeviceKind.touch);
    await shortDown.moveBy(const Offset(0, 40));
    await tester.pump();
    await shortDown.up();
    await tester.pumpAndSettle();
    expect(find.byType(ImagePreviewStage), findsOneWidget);
    expect(closed, isFalse);

    final dismissDown = await tester.startGesture(stageCenter, pointer: 62, kind: PointerDeviceKind.touch);
    await dismissDown.moveBy(const Offset(0, 110));
    await tester.pump();
    await dismissDown.up();
    await tester.pumpAndSettle();
    expect(find.byType(ImagePreviewStage), findsNothing);
    expect(find.byKey(const ValueKey('share-template-gallery')), findsOneWidget);
    expect(closed, isFalse);
  });

  testWidgets(
    'ShareSheet close animation fades gallery together with flying thumbs',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
    var closed = false;
    await tester.runAsync(() async {
      await tester.pumpWidget(
        _wrapShare(
          ShareSheet(
            items: _shareItems(),
            resolveOriginal: (_) async => null,
            onNeedThumbs: (_) {},
            onClose: () => closed = true,
            originGlobal: const Offset(200, 500),
          ),
          disableAnimations: false,
        ),
      );
      await tester.pumpAndSettle();
    });

    // Tap Back in gallery to trigger close animation (420ms).
    await tester.tap(find.text('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));

    final galleryOpacity = tester.widget<Opacity>(
      find.ancestor(of: find.byKey(const ValueKey('share-template-gallery')), matching: find.byType(Opacity)).first,
    );
    expect(galleryOpacity.opacity, greaterThan(0.0));
    expect(galleryOpacity.opacity, lessThan(1.0));
    expect(closed, isFalse);

    await tester.pumpAndSettle();
    expect(closed, isTrue);
  });

  testWidgets(
    'ShareSheet return from detail preview flies active template back to its gallery card rect',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
      await tester.runAsync(() async {
        await tester.pumpWidget(
          _wrapShare(
            ShareSheet(
              items: _shareItems(),
              resolveOriginal: (_) async => null,
              onNeedThumbs: (_) {},
              onClose: () {},
            ),
            disableAnimations: false,
          ),
        );
        await tester.pumpAndSettle();
      });

      // Record the exact screen rect of the 'board' card in the gallery.
      final boardCardFinder = find.byKey(const ValueKey('share-gallery-card-board'));
      expect(boardCardFinder, findsOneWidget);
      final boardGalleryTopLeft = tester.getTopLeft(boardCardFinder);

      // Tap 'desk' to enter detail preview, then swipe left to 'board'.
      await tester.tap(find.byKey(const ValueKey('share-gallery-card-desk')));
      await tester.pumpAndSettle();
      expect(find.textContaining('1/$polaroidCount'), findsOneWidget);

      final swipeLeft = await tester.startGesture(const Offset(500, 300), pointer: 81, kind: PointerDeviceKind.touch);
      await swipeLeft.moveBy(const Offset(-120, 0));
      await tester.pump();
      await swipeLeft.up();
      await tester.pumpAndSettle();
      expect(find.textContaining('2/$polaroidCount'), findsOneWidget);

      final beforePreviewRect = tester.getRect(find.byType(SeamlessPreviewImage).last);

      // Tap Back to fly 'board' back into its gallery slot.
      await tester.tap(find.text('Back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));

      // Mid-flight: preview card is still mounted, shrunk toward the gallery card size,
      // and moving toward 'board's gallery card position.
      expect(find.byType(ImagePreviewStage), findsOneWidget);
      final midPreviewRect = tester.getRect(find.byType(SeamlessPreviewImage).last);
      expect(midPreviewRect.width, lessThan(beforePreviewRect.width * 0.92));
      expect(
        (midPreviewRect.topLeft - boardGalleryTopLeft).distance,
        lessThan((beforePreviewRect.topLeft - boardGalleryTopLeft).distance),
      );

      await tester.pumpAndSettle();
      expect(find.byType(ImagePreviewStage), findsNothing);
      expect(find.text('Templates'), findsOneWidget);
    },
  );
}
