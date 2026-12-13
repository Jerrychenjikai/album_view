import 'dart:typed_data';

import 'package:album_viewer/l10n/app_localizations.dart';
import 'package:album_viewer/models/media_asset.dart';
import 'package:album_viewer/share/share_card.dart';
import 'package:album_viewer/timeline/time_resolution.dart';
import 'package:album_viewer/ui/batch_preview.dart';
import 'package:album_viewer/ui/share_sheet.dart';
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

    testWidgets('ShareSheet settings dropdown exposes Font submenu with default and all three custom fonts', (tester) async {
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
  });
}
