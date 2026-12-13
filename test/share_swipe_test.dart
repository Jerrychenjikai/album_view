import 'dart:math' as math;
import 'dart:typed_data';

import 'package:album_viewer/l10n/app_localizations.dart';
import 'package:album_viewer/models/media_asset.dart';
import 'package:album_viewer/share/share_card.dart';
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
        final isPortrait = style.id == 'film' || style.id == 'polaroid';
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

        // High (export): 2x width & 2x height (3456x2304 or 2304x3456).
        expect(full!.width, isPortrait ? 2304 : 3456, reason: 'Export width for ${style.id}');
        expect(full.height, isPortrait ? 3456 : 2304, reason: 'Export height for ${style.id}');

        // Medium (preview): matches previous 1x resolution (1728x1152 or 1152x1728).
        expect(preview!.width, isPortrait ? 1152 : 1728, reason: 'Preview width for ${style.id}');
        expect(preview.height, isPortrait ? 1728 : 1152, reason: 'Preview height for ${style.id}');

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

  testWidgets('ShareSheet horizontal swipe reveals preloaded neighbor thumbnail and switches styles', (tester) async {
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

    expect(find.textContaining('1/${shareStyles.length}'), findsOneWidget);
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
    expect(find.textContaining('1/${shareStyles.length}'), findsOneWidget);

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
    expect(find.textContaining('2/${shareStyles.length}'), findsOneWidget);
    expect(find.byKey(const ValueKey('share-thumb-board')), findsOneWidget);
    expect(find.byKey(const ValueKey('share-neighbor-desk')), findsOneWidget);

    // Short slow swipe right (< 48px) springs back and stays on style 2.
    final shortSwipe = await tester.startGesture(const Offset(300, 300), pointer: 12, kind: PointerDeviceKind.touch);
    await shortSwipe.moveBy(const Offset(24, 0));
    await tester.pump(const Duration(milliseconds: 200));
    await shortSwipe.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('2/${shareStyles.length}'), findsOneWidget);

    // Swipe right -> returns to style 1 (desk).
    final swipeRight = await tester.startGesture(const Offset(300, 300), pointer: 13, kind: PointerDeviceKind.touch);
    await swipeRight.moveBy(const Offset(100, 0));
    await tester.pump();
    await swipeRight.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('1/${shareStyles.length}'), findsOneWidget);
    expect(find.byKey(const ValueKey('share-thumb-desk')), findsOneWidget);
  });

  testWidgets('ShareSheet desktop arrow keys switch styles', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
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
      expect(find.textContaining('1/${shareStyles.length}'), findsOneWidget);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.textContaining('2/${shareStyles.length}'), findsOneWidget);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(find.textContaining('1/${shareStyles.length}'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('ShareSheet keeps previous card visible without blank flash while updating selection', (tester) async {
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
      for (var i = 0; i < 15; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
        if (find.byKey(const ValueKey('share-thumb-desk')).evaluate().isNotEmpty) {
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
}
