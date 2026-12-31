import 'dart:typed_data';

import 'package:album_viewer/l10n/app_localizations.dart';
import 'package:album_viewer/models/media_asset.dart';
import 'package:album_viewer/share/share_card.dart';
import 'package:album_viewer/timeline/time_resolution.dart';
import 'package:album_viewer/ui/batch_preview.dart';
import 'package:album_viewer/ui/share_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

Uint8List _samplePhotoBytes() {
  final image = img.Image(width: 64, height: 64);
  img.fill(image, color: img.ColorRgb8(180, 140, 100));
  return Uint8List.fromList(img.encodeJpg(image, quality: 90));
}

Widget _wrapWithLocale(Locale locale, Widget child) {
  return MediaQuery(
    data: const MediaQueryData(size: Size(800, 600), disableAnimations: true),
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  group('BatchPreview Polaroid location caption', () {
    testWidgets('renders localized city below time and leaves blank when missing (en)', (tester) async {
      final items = [
        MediaAsset(
          id: 'with-city',
          filePath: '/photos/a.jpg',
          fileName: 'a.jpg',
          kind: MediaKind.image,
          createdAt: DateTime(2024, 6, 2, 10, 15),
          gps: const GpsInfo(latitude: 43.6532, longitude: -79.3832, city: '多伦多'),
        ),
        MediaAsset(
          id: 'no-gps',
          filePath: '/photos/b.jpg',
          fileName: 'b.jpg',
          kind: MediaKind.image,
          createdAt: DateTime(2024, 6, 2, 10, 30),
        ),
      ];

      await tester.pumpWidget(
        _wrapWithLocale(
          const Locale('en'),
          BatchPreview(
            items: items,
            rows: 1,
            resolution: TimeResolution.day,
            onClose: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Jun 2  10:15'), findsOneWidget);
      expect(find.text('Toronto'), findsOneWidget);
      expect(find.text('Jun 2  10:30'), findsOneWidget);
      // Card without GPS renders an empty location text rather than "No location" or coordinates.
      expect(find.text(''), findsOneWidget);
      expect(find.text('No location'), findsNothing);
    });

    testWidgets('renders Chinese city name in zh locale', (tester) async {
      final items = [
        MediaAsset(
          id: 'with-city-zh',
          filePath: '/photos/c.jpg',
          fileName: 'c.jpg',
          kind: MediaKind.image,
          createdAt: DateTime(2024, 6, 2, 10, 15),
          gps: const GpsInfo(latitude: 43.6532, longitude: -79.3832),
        ),
      ];

      await tester.pumpWidget(
        _wrapWithLocale(
          const Locale('zh'),
          BatchPreview(
            items: items,
            rows: 1,
            resolution: TimeResolution.day,
            onClose: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('6月2日  10:15'), findsOneWidget);
      expect(find.text('多伦多'), findsOneWidget);
    });
  });

  group('Share card Polaroid time and location captions', () {
    test('sharePolaroidTimeLabel formats dates by locale and returns empty for null', () {
      final date = DateTime(2024, 6, 2, 10, 15);
      expect(sharePolaroidTimeLabel(date, languageCode: 'zh'), '2024年6月2日');
      expect(sharePolaroidTimeLabel(date, languageCode: 'en'), 'Jun 2, 2024');
      expect(sharePolaroidTimeLabel(null, languageCode: 'zh'), '');
      expect(sharePolaroidTimeLabel(null, languageCode: 'en'), '');
    });

    testWidgets('Polaroid styles render time and location; non-Polaroid styles do not', (tester) async {
      final photo = _samplePhotoBytes();
      final photos = [photo, photo];
      final dates = [DateTime(2024, 6, 2, 10, 15), DateTime(2024, 6, 3, 14, 20)];
      final locations = ['Toronto', null];

      await tester.runAsync(() async {
        // Polaroid styles must change when time/location are provided vs omitted,
        // and when location is provided vs blank.
        for (final styleId in const ['desk', 'board', 'album', 'polaroid']) {
          final plain = await composeShareCard(photos, styleId: styleId, watermark: 'LightTable');
          final timeOnly = await composeShareCard(
            photos,
            styleId: styleId,
            watermark: 'LightTable',
            photoDates: dates,
            photoLocations: const [null, null],
            languageCode: 'en',
          );
          final timeAndLoc = await composeShareCard(
            photos,
            styleId: styleId,
            watermark: 'LightTable',
            photoDates: dates,
            photoLocations: locations,
            languageCode: 'en',
          );
          expect(plain, isNotEmpty, reason: 'Expected output for $styleId');
          expect(timeOnly, isNot(equals(plain)), reason: 'Expected time caption on Polaroid style $styleId');
          expect(timeAndLoc, isNot(equals(timeOnly)), reason: 'Expected location caption on Polaroid style $styleId');
        }

        // Non-Polaroid styles must NOT add time or location.
        for (final styleId in const ['gallery', 'frames', 'film']) {
          final plain = await composeShareCard(photos, styleId: styleId, watermark: 'LightTable');
          final withMeta = await composeShareCard(
            photos,
            styleId: styleId,
            watermark: 'LightTable',
            photoDates: dates,
            photoLocations: locations,
            languageCode: 'en',
          );
          expect(plain, isNotEmpty, reason: 'Expected output for $styleId');
          expect(withMeta, equals(plain), reason: 'Non-Polaroid style $styleId should not add time/location');
        }
      });
    });

    testWidgets('switching captionFont between standard and custom fonts changes Polaroid output', (tester) async {
      final photo = _samplePhotoBytes();
      final dates = [DateTime(2024, 6, 2, 10, 15)];
      final locations = ['多伦多'];

      expect(ShareCaptionFont.standard.fontFamily, isNull);
      expect(ShareCaptionFont.yrdzst.fontFamily, 'YRDZST');
      expect(ShareCaptionFont.zcoolKuaile.fontFamily, 'ZCOOLKuaiLe');
      expect(ShareCaptionFont.zhiMangXing.fontFamily, 'ZhiMangXing');

      await tester.runAsync(() async {
        final standard = await composeShareCard(
          [photo],
          styleId: 'desk',
          watermark: '光桌｜LightTable',
          photoDates: dates,
          photoLocations: locations,
          languageCode: 'zh',
          captionFont: ShareCaptionFont.standard,
        );
        expect(standard, isNotEmpty);

        for (final font in const [
          ShareCaptionFont.yrdzst,
          ShareCaptionFont.zcoolKuaile,
          ShareCaptionFont.zhiMangXing,
        ]) {
          final rendered = await composeShareCard(
            [photo],
            styleId: 'desk',
            watermark: '光桌｜LightTable',
            photoDates: dates,
            photoLocations: locations,
            languageCode: 'zh',
            captionFont: font,
          );
          expect(rendered, isNotEmpty, reason: 'Expected output for $font');
          expect(rendered, isNot(equals(standard)), reason: 'Expected $font to differ from standard font');
        }
      });
    });

    testWidgets(
      'ShareSheet settings dropdown exposes Font submenu with default and all three custom fonts',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
      final items = [
        MediaAsset(
          id: 'share-photo-1',
          filePath: '/photos/share1.jpg',
          fileName: 'share1.jpg',
          kind: MediaKind.image,
          createdAt: DateTime(2024, 6, 2, 10, 15),
          gps: const GpsInfo(latitude: 43.6532, longitude: -79.3832, city: '多伦多'),
          thumbnailBytes: _samplePhotoBytes(),
        ),
      ];

      await tester.pumpWidget(
        _wrapWithLocale(
          const Locale('zh'),
          ShareSheet(
            items: items,
            resolveOriginal: (_) async => null,
            onNeedThumbs: (_) {},
            onClose: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Enter detail preview from the template gallery.
      expect(find.text('设置'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('share-gallery-card-desk')));
      await tester.pumpAndSettle();

      // Open level 1 settings dropdown.
      expect(find.text('设置'), findsOneWidget);
      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();

      // Level 1 shows "字体".
      expect(find.text('字体'), findsOneWidget);

      // Open level 2 font submenu.
      await tester.tap(find.text('字体'));
      await tester.pumpAndSettle();

      // Level 2 shows default and the three custom fonts.
      expect(find.text('默认'), findsOneWidget);
      expect(find.text('杨任东竹石体'), findsOneWidget);
      expect(find.text('ZCOOL KuaiLe'), findsOneWidget);
      expect(find.text('Zhi Mang Xing'), findsOneWidget);

      // Select "杨任东竹石体".
      await tester.tap(find.text('杨任东竹石体'));
      await tester.pumpAndSettle();

      // Menu closes cleanly after selection.
      expect(find.text('杨任东竹石体'), findsNothing);
    });

    test('sharePolaroidTimeLabel formats all separator, order, language, and showYear combinations', () {
      final date = DateTime(2024, 6, 2, 10, 15);

      // Chinese: named / dash / dot, with and without year.
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'zh', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.named, showYear: true)),
        '2024年6月2日',
      );
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'zh', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.named, showYear: false)),
        '6月2日',
      );
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'zh', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.dash, showYear: true)),
        '2024-06-02',
      );
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'zh', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.dash, showYear: false)),
        '06-02',
      );
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'zh', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.dot, showYear: true)),
        '2024.06.02',
      );
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'zh', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.dot, showYear: false)),
        '06.02',
      );

      // English: named with mdy / dmy / ymd, with and without year.
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'en', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.named, order: ShareDateOrder.mdy, showYear: true)),
        'Jun 2, 2024',
      );
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'en', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.named, order: ShareDateOrder.mdy, showYear: false)),
        'Jun 2',
      );
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'en', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.named, order: ShareDateOrder.dmy, showYear: true)),
        '2 Jun 2024',
      );
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'en', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.named, order: ShareDateOrder.dmy, showYear: false)),
        '2 Jun',
      );
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'en', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.named, order: ShareDateOrder.ymd, showYear: true)),
        '2024 Jun 2',
      );

      // English: dash and dot with mdy / dmy / ymd.
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'en', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.dash, order: ShareDateOrder.mdy, showYear: true)),
        '06-02-2024',
      );
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'en', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.dash, order: ShareDateOrder.dmy, showYear: true)),
        '02-06-2024',
      );
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'en', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.dash, order: ShareDateOrder.dmy, showYear: false)),
        '02-06',
      );
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'en', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.dot, order: ShareDateOrder.ymd, showYear: true)),
        '2024.06.02',
      );
      expect(
        sharePolaroidTimeLabel(date, languageCode: 'en', dateFormat: const ShareDateFormat(separator: ShareDateSeparator.dot, order: ShareDateOrder.mdy, showYear: false)),
        '06.02',
      );
    });

    testWidgets(
      'ShareSheet settings exposes Language and Date Format with English-only Order and Show Year checkbox',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
      final items = [
        MediaAsset(
          id: 'share-photo-lang',
          filePath: '/photos/share1.jpg',
          fileName: 'share1.jpg',
          kind: MediaKind.image,
          createdAt: DateTime(2024, 6, 2, 10, 15),
          gps: const GpsInfo(latitude: 43.6532, longitude: -79.3832, city: '多伦多'),
          thumbnailBytes: _samplePhotoBytes(),
        ),
      ];

      await tester.pumpWidget(
        _wrapWithLocale(
          const Locale('zh'),
          ShareSheet(
            items: items,
            resolveOriginal: (_) async => null,
            onNeedThumbs: (_) {},
            onClose: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('share-gallery-card-desk')));
      await tester.pumpAndSettle();

      // Open Settings -> Date Format while language is Chinese.
      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();
      expect(find.text('语言'), findsOneWidget);
      expect(find.text('日期格式'), findsOneWidget);

      await tester.tap(find.text('日期格式'));
      await tester.pumpAndSettle();

      // Separator options and Show Year checkbox are shown; Order is hidden in Chinese.
      expect(find.text('分隔符'), findsOneWidget);
      expect(find.text('2024年6月2日'), findsOneWidget);
      expect(find.text('2024-06-02'), findsOneWidget);
      expect(find.text('2024.06.02'), findsOneWidget);
      expect(find.text('顺序'), findsNothing);
      expect(find.text('显示年份'), findsOneWidget);

      // Uncheck Show Year -> separator previews update without year.
      await tester.tap(find.text('显示年份'));
      await tester.pumpAndSettle();
      expect(find.text('6月2日'), findsOneWidget);
      expect(find.text('06-02'), findsOneWidget);
      expect(find.text('06.02'), findsOneWidget);

      // Switch Language to English.
      await tester.tap(find.text('语言'));
      await tester.pumpAndSettle();
      expect(find.text('中文'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();

      // Reopen Settings -> Date Format -> Order section now appears.
      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('日期格式'));
      await tester.pumpAndSettle();

      expect(find.text('顺序'), findsOneWidget);
      expect(find.text('月 / 日 / 年'), findsOneWidget);
      expect(find.text('日 / 月 / 年'), findsOneWidget);
      expect(find.text('年 / 月 / 日'), findsOneWidget);
      expect(find.text('Jun 2'), findsOneWidget);

      // Switch order to DMY -> English separator preview updates to "2 Jun".
      await tester.tap(find.text('日 / 月 / 年'));
      await tester.pumpAndSettle();
      expect(find.text('2 Jun'), findsOneWidget);
    });

    testWidgets('showHolidayStickers hides stickers when false and different seeds randomize sticker rendering', (tester) async {
      final photo = _samplePhotoBytes();
      final christmas = [DateTime(2024, 12, 25, 14, 0)];

      await tester.runAsync(() async {
        final noSticker = await composeShareCard(
          [photo],
          styleId: 'desk',
          watermark: '光桌｜LightTable',
          photoDates: christmas,
          photoSeeds: const ['xmas-share'],
          showHolidayStickers: false,
        );
        final withStickerA = await composeShareCard(
          [photo],
          styleId: 'desk',
          watermark: '光桌｜LightTable',
          photoDates: christmas,
          photoSeeds: const ['xmas-share'],
          showHolidayStickers: true,
        );
        final withStickerB = await composeShareCard(
          [photo],
          styleId: 'desk',
          watermark: '光桌｜LightTable',
          photoDates: christmas,
          photoSeeds: const ['xmas-share-42'],
          showHolidayStickers: true,
        );
        expect(withStickerA, isNot(equals(noSticker)));
        expect(withStickerB, isNot(equals(noSticker)));
        expect(withStickerB, isNot(equals(withStickerA)));
      });
    });

    testWidgets(
      'ShareSheet settings exposes Show City and Show Holiday Stickers checkboxes',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
      final items = [
        MediaAsset(
          id: 'xmas-photo',
          filePath: '/photos/xmas.jpg',
          fileName: 'xmas.jpg',
          kind: MediaKind.image,
          createdAt: DateTime(2024, 12, 25, 14, 0),
          gps: const GpsInfo(latitude: 43.6532, longitude: -79.3832, city: '多伦多'),
          thumbnailBytes: _samplePhotoBytes(),
        ),
      ];

      await tester.pumpWidget(
        _wrapWithLocale(
          const Locale('zh'),
          ShareSheet(
            items: items,
            resolveOriginal: (_) async => null,
            onNeedThumbs: (_) {},
            onClose: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('share-gallery-card-desk')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('设置'));
      await tester.pumpAndSettle();

      expect(find.text('显示城市'), findsOneWidget);
      expect(find.text('显示节日贴纸'), findsOneWidget);
      // No Live Photos selected -> Live Photo submenu is hidden.
      expect(find.text('分享为实况照片'), findsNothing);

      final cityBox = find.ancestor(of: find.text('显示城市'), matching: find.byType(CheckboxMenuButton));
      final stickerBox = find.ancestor(of: find.text('显示节日贴纸'), matching: find.byType(CheckboxMenuButton));
      expect(tester.widget<CheckboxMenuButton>(cityBox).value, isTrue);
      expect(tester.widget<CheckboxMenuButton>(stickerBox).value, isTrue);

      // Uncheck Show City.
      await tester.tap(find.text('显示城市'));
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxMenuButton>(cityBox).value, isFalse);

      // Uncheck then re-check Show Holiday Stickers (re-rolls sticker selection).
      await tester.tap(find.text('显示节日贴纸'));
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxMenuButton>(stickerBox).value, isFalse);

      await tester.tap(find.text('显示节日贴纸'));
      await tester.pumpAndSettle();
      expect(tester.widget<CheckboxMenuButton>(stickerBox).value, isTrue);
    });
  });
}
