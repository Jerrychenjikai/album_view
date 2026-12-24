import 'package:album_viewer/l10n/app_localizations.dart';
import 'package:album_viewer/l10n/app_localizations_en.dart';
import 'package:album_viewer/loaders/image_loader.dart';
import 'package:album_viewer/models/media_asset.dart';
import 'package:album_viewer/models/media_filter.dart';
import 'package:album_viewer/state/album_controller.dart';
import 'package:album_viewer/timeline/time_resolution.dart';
import 'package:album_viewer/ui/album_home_page.dart';
import 'package:album_viewer/ui/batch_preview.dart';
import 'package:album_viewer/ui/preview/polaroid_card.dart';
import 'package:album_viewer/ui/preview/slice_bar.dart';
import 'package:album_viewer/ui/timeline_board.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeLoader implements ImageLoader {
  final List<MediaAsset> items;

  const _FakeLoader(this.items);

  @override
  bool get canConfigureFolder => false;

  @override
  Future<void> setImagePath(String path) async {}

  @override
  Future<String?> storedImagePath() async => null;

  @override
  Future<String> describeSource() async => '';

  @override
  Future<List<MediaAsset>> load({
    MediaFilter filter = const MediaFilter(),
    bool refresh = false,
    void Function(List<MediaAsset> batch)? onBatch,
    void Function(LoadProgress progress)? onProgress,
  }) async => items;

  @override
  Future<MediaAsset> ensureThumbnail(MediaAsset asset) async => asset;

  @override
  Future<MediaAsset> ensureDetails(MediaAsset asset) async => asset;

  @override
  Future<String?> materializeOriginal(MediaAsset asset) async => null;

  @override
  Future<bool> isLivePhoto(MediaAsset asset) async => false;

  @override
  Future<String?> materializeLivePhotoVideo(MediaAsset asset) async => null;

  @override
  Future<void> reveal(MediaAsset asset) async {}
}

List<MediaAsset> _batchAssets(int count, {bool multiDay = false}) {
  return List.generate(
    count,
    (index) => MediaAsset(
      id: 'asset-$index',
      filePath: '/photos/roll/asset-$index.jpg',
      fileName: 'asset-$index.jpg',
      kind: MediaKind.image,
      createdAt: multiDay
          ? DateTime(2024, 6, 1 + (index % 4), 10 + (index ~/ 60), index % 60)
          : DateTime(2024, 6, 2, 10 + (index ~/ 60), index % 60),
      albumName: 'roll',
      width: 3000,
      height: 2000,
    ),
  );
}

Widget _wrapWithSafeArea(Widget child, {required Size size, required EdgeInsets padding}) {
  return MediaQuery(
    data: MediaQueryData(
      size: size,
      padding: padding,
      viewPadding: padding,
      disableAnimations: true,
    ),
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: child,
    ),
  );
}

void main() {
  testWidgets('AlbumHomePage timeline spans full width while toolbar preserves safe-area insets in landscape', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    const screenSize = Size(900, 420);
    const safePadding = EdgeInsets.fromLTRB(59, 20, 59, 21);
    tester.view.physicalSize = screenSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = AlbumController(_FakeLoader(_batchAssets(6, multiDay: true)));
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrapWithSafeArea(
        AlbumHomePage(controller: controller),
        size: screenSize,
        padding: safePadding,
      ),
    );
    await tester.pumpAndSettle();

    // TimelineBoard must extend edge-to-edge across the entire screen width and bottom safe area.
    final boardRect = tester.getRect(find.byType(TimelineBoard));
    expect(boardRect.left, 0.0);
    expect(boardRect.right, screenSize.width);
    expect(boardRect.bottom, screenSize.height);

    // Toolbar title must preserve its distance from the left and top safe areas (16 + safe.left, >= 8 + safe.top).
    final titleRect = tester.getRect(find.text('LightTable'));
    expect(titleRect.left, closeTo(16 + safePadding.left, 0.5));
    expect(titleRect.top, greaterThanOrEqualTo(8 + safePadding.top));

    // Rightmost toolbar button must stay clear of the right safe area (right <= screenWidth - safe.right - 8).
    final shareRect = tester.getRect(find.text('Share'));
    expect(shareRect.right, lessThanOrEqualTo(screenSize.width - safePadding.right - 8));
  });

  testWidgets('BatchPreview scrolls edge-to-edge through landscape safe areas while preserving UI insets', (tester) async {
    const screenSize = Size(900, 420);
    const safePadding = EdgeInsets.fromLTRB(59, 20, 59, 21);
    tester.view.physicalSize = screenSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrapWithSafeArea(
        Scaffold(
          body: BatchPreview(
            items: _batchAssets(previewPhotoLimit + 10, multiDay: true),
            rows: 1,
            resolution: TimeResolution.month,
            onClose: () {},
          ),
        ),
        size: screenSize,
        padding: safePadding,
      ),
    );
    await tester.pumpAndSettle();

    // BatchPreview itself spans full width & height.
    final previewRect = tester.getRect(find.byType(BatchPreview));
    expect(previewRect, const Rect.fromLTWH(0, 0, 900, 420));

    // PreviewSliceBar spans full width horizontally and sits at safe.top + 8.
    final barRect = tester.getRect(find.byType(PreviewSliceBar));
    expect(barRect.left, 0.0);
    expect(barRect.right, screenSize.width);
    expect(barRect.top, closeTo(safePadding.top + 8, 0.5));

    // Bottom hint text preserves bottom safe area (bottom == 14 + safe.bottom).
    final hintRect = tester.getRect(find.text(AppLocalizationsEn().previewHintGridMobile));
    expect(screenSize.height - hintRect.bottom, closeTo(14 + safePadding.bottom, 1.0));
    expect(hintRect.left, greaterThanOrEqualTo(safePadding.left));
    expect(hintRect.right, lessThanOrEqualTo(screenSize.width - safePadding.right));

    // At offset 0, the leftmost card starts at 28 + safe.left.
    final cardRectsBefore = tester.widgetList<PolaroidCard>(find.byType(PolaroidCard)).map((card) {
      return tester.getRect(find.byWidget(card));
    }).toList()
      ..sort((a, b) => a.left.compareTo(b.left));
    expect(cardRectsBefore.first.left, closeTo(28 + safePadding.left, 0.5));

    // Scroll horizontally: cards must glide into the left safe area (left < safe.left).
    tester.binding.handlePointerEvent(
      const PointerScrollEvent(
        position: Offset(450, 210),
        scrollDelta: Offset(100, 0),
      ),
    );
    await tester.pump();

    final cardRectsDuring = tester.widgetList<PolaroidCard>(find.byType(PolaroidCard)).map((card) {
      return tester.getRect(find.byWidget(card));
    }).toList()
      ..sort((a, b) => a.left.compareTo(b.left));
    expect(cardRectsDuring.first.left, lessThan(safePadding.left));
  });
}
