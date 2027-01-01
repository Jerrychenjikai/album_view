import 'dart:io';
import 'dart:math' as math;

import 'package:album_viewer/l10n/app_localizations.dart';
import 'package:album_viewer/models/media_asset.dart';
import 'package:album_viewer/share/custom_share_palette.dart';
import 'package:album_viewer/share/share_card.dart';
import 'package:album_viewer/ui/share_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

Uint8List _samplePhotoBytes({int width = 120, int height = 80, int r = 72, int g = 132, int b = 186}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(r, g, b));
  // Draw a crisp high-contrast stripe so Gaussian blur produces a measurable difference.
  for (var y = 0; y < height; y++) {
    for (var x = width ~/ 3; x < width * 2 ~/ 3; x++) {
      image.setPixelRgb(x, y, 240, 220, 180);
    }
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: 90));
}

List<MediaAsset> _fiveItems() => [
      for (var i = 0; i < 5; i++)
        MediaAsset(
          id: 'custom-photo-$i',
          filePath: '/photos/custom$i.jpg',
          fileName: 'custom$i.jpg',
          kind: MediaKind.image,
          createdAt: DateTime(2024, 6, 2 + i, 10, 0),
          thumbnailBytes: _samplePhotoBytes(
            width: i == 0 ? 150 : 120,
            height: i == 0 ? 100 : 90,
            r: 60 + i * 25,
            g: 100 + i * 15,
            b: 160 - i * 15,
          ),
        ),
    ];

Widget _wrapShare(Widget child) {
  return MediaQuery(
    data: const MediaQueryData(size: Size(390, 700), disableAnimations: true),
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  test('extractBackgroundThemeColors extracts 5 distinct theme colors from a 5-band image', () {
    final bands = [
      (220, 40, 40),
      (40, 190, 60),
      (40, 90, 220),
      (230, 210, 40),
      (160, 50, 200),
    ];
    final image = img.Image(width: 100, height: 50);
    for (var i = 0; i < bands.length; i++) {
      final c = bands[i];
      for (var y = 0; y < 50; y++) {
        for (var x = i * 20; x < (i + 1) * 20; x++) {
          image.setPixelRgb(x, y, c.$1, c.$2, c.$3);
        }
      }
    }
    final bytes = Uint8List.fromList(img.encodeJpg(image, quality: 95));
    final palette = extractBackgroundThemeColors(bytes, count: 5);
    expect(palette.length, 5);
    for (final expected in bands) {
      final matched = palette.any((c) {
        final dr = ((c.r * 255).round() - expected.$1).abs();
        final dg = ((c.g * 255).round() - expected.$2).abs();
        final db = ((c.b * 255).round() - expected.$3).abs();
        return dr < 35 && dg < 35 && db < 35;
      });
      expect(matched, isTrue, reason: 'Expected theme color near $expected in $palette');
    }
  });

  test('buildCustomShareLayouts computes minimal bounding box and centers + maximizes inside canvas', () {
    const polaroid = SharePolaroidStyle(frame: Color(0xFFF7F5F0), ink: Color(0xFF4A3424));
    for (final arrangement in CustomShareLayoutArrangement.values) {
      final cw = arrangement.isLandscape ? 3456.0 : 2304.0;
      final ch = arrangement.isLandscape ? 2304.0 : 3456.0;
      for (final borderStyle in CustomShareBorderStyle.values) {
        final layouts = buildCustomShareLayouts(
          cw: cw,
          ch: ch,
          arrangement: arrangement,
          borderStyle: borderStyle,
          polaroidStyle: polaroid,
          marginFrac: 0.06,
        );
        expect(layouts.length, 3);
        for (var c = 0; c < 3; c++) {
          final slots = layouts[c];
          expect(slots.length, c + 1);
          var minX = double.infinity;
          var maxX = double.negativeInfinity;
          var minY = double.infinity;
          var maxY = double.negativeInfinity;
          for (final slot in slots) {
            for (final pt in slot.quad) {
              expect(pt.dx, inInclusiveRange(0.03, 0.97));
              expect(pt.dy, inInclusiveRange(0.03, 0.97));
              minX = math.min(minX, pt.dx);
              maxX = math.max(maxX, pt.dx);
              minY = math.min(minY, pt.dy);
              maxY = math.max(maxY, pt.dy);
            }
          }
          // Borderless cards touch the exact 0.06 safe margin on at least one axis and are centered at (0.5, 0.5).
          if (borderStyle == CustomShareBorderStyle.none) {
            expect((minX + maxX) / 2, closeTo(0.5, 0.01));
            expect((minY + maxY) / 2, closeTo(0.5, 0.01));
            final touchesHoriz = (maxX - minX - 0.88).abs() < 0.02;
            final touchesVert = (maxY - minY - 0.88).abs() < 0.02;
            expect(touchesHoriz || touchesVert, isTrue, reason: 'Expected maximized bounds for $arrangement (${c + 1})');
          }
        }
      }
    }
  });

  testWidgets('CustomShareTemplateStore persists JSON + background and renders sharp vs blurred cards', (tester) async {
    final tempDir = Directory.systemTemp.createTempSync('custom_share_store_test_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final store = CustomShareTemplateStore(directoryProvider: () async => tempDir);
    final bgBytes = _samplePhotoBytes(width: 150, height: 100);
    final photoBytes = _samplePhotoBytes(width: 120, height: 90, r: 180, g: 80, b: 90);

    await tester.runAsync(() async {
      final template = CustomShareTemplate(
        id: 'custom_test_1',
        name: 'Custom 1',
        backgroundPath: '',
        canvasWidth: 3456,
        canvasHeight: 2304,
        borderStyle: CustomShareBorderStyle.polaroid,
        blurStrength: 0.0,
        arrangement: CustomShareLayoutArrangement.landscapeRow,
      );
      final afterSave = await store.save(template, backgroundBytes: bgBytes);
      expect(afterSave.length, 1);
      final bgPath = afterSave.first.backgroundPath;
      // Sharp 3 tiers exist on disk immediately; blurred tiers are created when blurStrength > 0.
      for (final tier in ['thumb', 'preview', 'full']) {
        expect(
          File(customBackgroundTierPath(bgPath, tier: tier, blurred: false)).existsSync(),
          isTrue,
        );
      }

      // Reload from disk via a fresh store instance.
      final reloaded = await CustomShareTemplateStore(directoryProvider: () async => tempDir).loadAll();
      expect(reloaded.length, 1);
      expect(reloaded.first.id, 'custom_test_1');
      expect(reloaded.first.arrangement, CustomShareLayoutArrangement.landscapeRow);
      expect(reloaded.first.blurStrength, 0.0);

      // Verify all 3 resolution tiers render cleanly for custom templates.
      final sharpThumb = await composeShareCardThumbnail([photoBytes], styleId: 'custom_test_1');
      final sharpPreview = await composeShareCardPreview([photoBytes], styleId: 'custom_test_1');
      final sharpFull = await composeShareCard([photoBytes], styleId: 'custom_test_1');
      expect(img.decodeImage(sharpThumb)!.width, shareThumbnailMaxDimension);
      expect(img.decodeImage(sharpPreview)!.width, sharePreviewMaxDimension);
      expect(img.decodeImage(sharpFull)!.width, shareExportMaxDimension);

      // Save blurred version (0.65) with recacheBlur -> all 6 tier files exist and output differs.
      await store.save(reloaded.first.copyWith(blurStrength: 0.65), recacheBlur: true);
      final tierPaths = allCustomBackgroundTierPaths(bgPath);
      expect(tierPaths.length, 6);
      for (final path in tierPaths) {
        expect(File(path).existsSync(), isTrue, reason: 'Expected cached tier file $path');
      }
      final blurredThumb = await composeShareCardThumbnail([photoBytes], styleId: 'custom_test_1');
      expect(blurredThumb, isNotEmpty);
      expect(listEquals(sharpThumb, blurredThumb), isFalse);

      // Thin border renders a distinct frame AND draws bottom-center LightTable watermark pill.
      await store.save(reloaded.first.copyWith(borderStyle: CustomShareBorderStyle.thin, blurStrength: 0.0));
      final thinWithWatermark = await composeShareCardPreview(
        [photoBytes],
        styleId: 'custom_test_1',
        watermark: 'LightTable',
      );
      final thinWithoutWatermark = await composeShareCardPreview(
        [photoBytes],
        styleId: 'custom_test_1',
        watermark: '',
      );
      expect(listEquals(thinWithWatermark, thinWithoutWatermark), isFalse);

      // Custom border color persists in JSON and changes thin border rendering.
      await store.save(
        reloaded.first.copyWith(
          borderStyle: CustomShareBorderStyle.thin,
          borderColorValue: 0xFF203848,
          blurStrength: 0.0,
        ),
      );
      final reloadedColored = await CustomShareTemplateStore(directoryProvider: () async => tempDir).loadAll();
      expect(reloadedColored.first.borderColorValue, 0xFF203848);
      final darkThinThumb = await composeShareCardThumbnail([photoBytes], styleId: 'custom_test_1');
      final lightThinTemplate = reloadedColored.first.copyWith(borderColorValue: defaultCustomBorderColorValue);
      await store.save(lightThinTemplate);
      final lightThinThumb = await composeShareCardThumbnail([photoBytes], styleId: 'custom_test_1');
      expect(listEquals(darkThinThumb, lightThinThumb), isFalse);

      // No border renders differently from thin border AND also draws bottom-center watermark pill.
      await store.save(reloaded.first.copyWith(borderStyle: CustomShareBorderStyle.none, blurStrength: 0.0));
      final noneWithWatermark = await composeShareCardPreview(
        [photoBytes],
        styleId: 'custom_test_1',
        watermark: 'LightTable',
      );
      expect(listEquals(noneWithWatermark, thinWithWatermark), isFalse);

      // Delete template -> JSON empty and ALL 6 cached tier files removed.
      final afterDelete = await store.delete('custom_test_1');
      expect(afterDelete, isEmpty);
      for (final path in tierPaths) {
        expect(File(path).existsSync(), isFalse, reason: 'Expected deleted tier file $path');
      }
      expect(shareTemplateSpecById('custom_test_1'), isNull);
    });
  });

  testWidgets(
    'ShareSheet Custom category: create with 4 photos, toggle Polaroid/blur/layout, save to gallery, and delete',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('custom_share_ui_test_');
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final store = CustomShareTemplateStore(directoryProvider: () async => tempDir);

      await tester.runAsync(() async {
        await tester.pumpWidget(
          _wrapShare(
            ShareSheet(
              items: _fiveItems(),
              resolveOriginal: (_) async => null,
              onNeedThumbs: (_) {},
              onClose: () {},
              customTemplateStore: store,
            ),
          ),
        );
        await tester.pumpAndSettle();
      });

      // Scroll down to reveal the Custom category with the Add Template button.
      await tester.drag(find.byKey(const ValueKey('share-template-gallery')), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('Custom'), findsOneWidget);
      expect(find.byKey(const ValueKey('share-add-custom-template')), findsOneWidget);

      // Tap '+' to enter the custom template editor (auto-save: no Save button).
      await tester.tap(find.byKey(const ValueKey('share-add-custom-template')));
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsNothing);
      expect(find.byKey(const ValueKey('share-custom-delete')), findsOneWidget);
      expect(find.text('Pick at least 1 photo as background first'), findsOneWidget);

      // Pick 4 photos from the bottom strip: 1st = BG (auto-saves), 2nd..4th = 1, 2, 3.
      await tester.runAsync(() async {
        for (var i = 0; i < 4; i++) {
          await tester.tapAt(Offset(12 + i * 66 + 29, 700 - 12 - 38));
          await Future<void>.delayed(const Duration(milliseconds: 80));
          await tester.pumpAndSettle();
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
      });
      expect(find.text('BG'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);

      // Picking a 5th photo shows the max-4 warning.
      await tester.tapAt(const Offset(12 + 4 * 66 + 29, 700 - 12 - 38));
      await tester.pumpAndSettle();
      expect(find.text('Up to 4 photos (1 background + 3 photos)'), findsOneWidget);

      // Open Settings -> verify custom options (Border submenu + Blur slider + Photo Layout).
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Border'), findsOneWidget);
      expect(find.text('Blur Background'), findsOneWidget);
      expect(find.byKey(const ValueKey('share-blur-slider')), findsOneWidget);
      expect(find.text('Photo Layout'), findsOneWidget);

      // Open Photo Layout submenu -> landscape options appear without leading checkmarks.
      await tester.tap(find.text('Photo Layout'));
      await tester.pumpAndSettle();
      expect(find.text('Overlap'), findsOneWidget);
      expect(find.text('Side by Side'), findsOneWidget);
      final overlapItem = find.ancestor(of: find.text('Overlap'), matching: find.byType(MenuItemButton));
      expect(tester.widget<MenuItemButton>(overlapItem).leadingIcon, isNull);
      await tester.tap(find.text('Side by Side'));
      await tester.pumpAndSettle();

      // Open Border submenu -> Polaroid, Thin, and None appear; selecting Thin disables Show City.
      await tester.tap(find.text('Border'));
      await tester.pumpAndSettle();
      expect(find.text('Polaroid Border'), findsOneWidget);
      expect(find.text('Thin Border'), findsOneWidget);
      expect(find.text('No Border'), findsOneWidget);
      await tester.tap(find.text('Thin Border'));
      await tester.pumpAndSettle();
      final cityBox = find.ancestor(of: find.text('Show City'), matching: find.byType(CheckboxMenuButton));
      expect(tester.widget<CheckboxMenuButton>(cityBox).onChanged, isNull);

      // Open Border Color submenu (enabled for Thin Border) -> shows circular color wheel + 5 theme colors.
      expect(find.text('Border Color'), findsOneWidget);
      await tester.tap(find.text('Border Color'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('share-color-wheel')), findsOneWidget);
      expect(find.text('Theme Colors'), findsOneWidget);
      for (var i = 0; i < 5; i++) {
        expect(find.byKey(ValueKey('share-theme-color-$i')), findsOneWidget);
      }
      // Tap a theme color swatch to apply it.
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('share-theme-color-0')));
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
      });

      // Switch Border to No Border -> Border Color becomes disabled.
      await tester.tap(find.text('Border'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No Border'));
      await tester.pumpAndSettle();
      final borderColorBtn = find.ancestor(of: find.text('Border Color'), matching: find.byType(MenuItemButton));
      expect(tester.widget<MenuItemButton>(borderColorBtn).onPressed, isNull);

      // Drag the Blur Background slider -> live low-res update, then commit + cache on release.
      await tester.runAsync(() async {
        final sliderRect = tester.getRect(find.byKey(const ValueKey('share-blur-slider')));
        await tester.dragFrom(
          Offset(sliderRect.left + 8, sliderRect.center.dy),
          Offset(sliderRect.width * 0.6, 0),
        );
        await Future<void>.delayed(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();
      });
      final sliderValue = tester.widget<Slider>(find.byKey(const ValueKey('share-blur-slider'))).value;
      expect(sliderValue, greaterThan(0.2));
      await tester.tapAt(const Offset(10, 350));
      await tester.pumpAndSettle();

      // Return to gallery -> auto-saved 'Custom 1' appears in the Custom category row!
      await tester.runAsync(() async {
        await tester.tap(find.text('Back'));
        await tester.pumpAndSettle();
        for (var i = 0; i < 30; i++) {
          if (find.text('Custom 1').evaluate().isNotEmpty) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
        }
      });
      expect(find.text('Custom 1'), findsOneWidget);

      // Re-open 'Custom 1' and verify two-tap icon-only delete confirmation.
      await tester.tap(find.text('Custom 1'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('share-custom-delete-idle')), findsOneWidget);
      expect(find.byKey(const ValueKey('share-custom-delete-confirm')), findsNothing);

      // 1st tap switches to confirm checkmark icon without deleting or showing dialogs/text.
      await tester.tap(find.byKey(const ValueKey('share-custom-delete')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('share-custom-delete-confirm')), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);

      // 2nd tap deletes template + caches and returns automatically to gallery.
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const ValueKey('share-custom-delete')));
        await Future<void>.delayed(const Duration(milliseconds: 120));
        await tester.pumpAndSettle();
      });
      expect(find.text('Custom 1'), findsNothing);
      expect(find.byKey(const ValueKey('share-add-custom-template')), findsOneWidget);
    },
  );

  testWidgets(
    'ShareSheet custom editor updates aspect ratio and background image when switching from landscape to portrait background',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
      final tempDir = Directory.systemTemp.createTempSync('custom_bg_switch_test_');
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });
      final store = CustomShareTemplateStore(directoryProvider: () async => tempDir);
      final items = [
        MediaAsset(
          id: 'bg-landscape',
          filePath: '/photos/bg_land.jpg',
          fileName: 'bg_land.jpg',
          kind: MediaKind.image,
          createdAt: DateTime(2024, 6, 2),
          width: 1800,
          height: 1000,
          thumbnailBytes: _samplePhotoBytes(width: 180, height: 100, r: 30, g: 120, b: 220),
        ),
        MediaAsset(
          id: 'bg-portrait',
          filePath: '/photos/bg_port.jpg',
          fileName: 'bg_port.jpg',
          kind: MediaKind.image,
          createdAt: DateTime(2024, 6, 3),
          width: 900,
          height: 1600,
          thumbnailBytes: _samplePhotoBytes(width: 90, height: 160, r: 220, g: 50, b: 40),
        ),
      ];

      await tester.runAsync(() async {
        await tester.pumpWidget(
          _wrapShare(
            ShareSheet(
              items: items,
              resolveOriginal: (_) async => null,
              onNeedThumbs: (_) {},
              onClose: () {},
              customTemplateStore: store,
            ),
          ),
        );
        await tester.pumpAndSettle();
      });

      await tester.drag(find.byKey(const ValueKey('share-template-gallery')), const Offset(0, -600));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('share-add-custom-template')));
      await tester.pumpAndSettle();

      // 1. Pick landscape photo as background.
      final draftThumbFinder = find.byKey(const ValueKey('share-thumb-__custom_draft__'));
      await tester.runAsync(() async {
        await tester.tapAt(const Offset(12 + 29, 700 - 12 - 38));
        for (var i = 0; i < 30; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
          if (draftThumbFinder.evaluate().isNotEmpty) break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pump();
      });
      expect(draftThumbFinder, findsOneWidget);
      final landBytes = (tester.widget<Image>(draftThumbFinder).image as MemoryImage).bytes;
      final landImg = img.decodeImage(landBytes)!;
      expect(landImg.width, greaterThan(landImg.height));
      final landRect = tester.getRect(draftThumbFinder);
      expect(landRect.width, greaterThan(landRect.height));

      // 2. Deselect landscape background, then pick portrait photo as new background.
      await tester.tapAt(const Offset(12 + 29, 700 - 12 - 38));
      await tester.pumpAndSettle();
      expect(find.text('Pick at least 1 photo as background first'), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tapAt(const Offset(12 + 66 + 29, 700 - 12 - 38));
        for (var i = 0; i < 30; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await tester.pump();
          if (draftThumbFinder.evaluate().isNotEmpty) break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      });

      expect(draftThumbFinder, findsOneWidget);
      final portBytes = (tester.widget<Image>(draftThumbFinder).image as MemoryImage).bytes;
      expect(listEquals(portBytes, landBytes), isFalse);
      final portImg = img.decodeImage(portBytes)!;
      expect(portImg.height, greaterThan(portImg.width));
      expect(portImg.width / portImg.height, closeTo(90 / 160, 0.05));
      final portRect = tester.getRect(draftThumbFinder);
      expect(portRect.height, greaterThan(portRect.width));

      // Verify persisted template JSON also updated to portrait orientation.
      await tester.runAsync(() async {
        final saved = await store.loadAll();
        expect(saved.length, 1);
        expect(saved.first.isLandscape, isFalse);
      });
    },
  );
}
