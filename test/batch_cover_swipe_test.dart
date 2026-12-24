import 'package:album_viewer/l10n/app_localizations.dart';
import 'package:album_viewer/loaders/image_loader.dart';
import 'package:album_viewer/models/media_asset.dart';
import 'package:album_viewer/models/media_batch.dart';
import 'package:album_viewer/models/media_filter.dart';
import 'package:album_viewer/state/album_controller.dart';
import 'package:album_viewer/ui/album_home_page.dart';
import 'package:album_viewer/ui/batch_stack.dart';
import 'package:album_viewer/ui/timeline_board.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubLoader implements ImageLoader {
  final List<MediaAsset> items;
  const _StubLoader([this.items = const []]);

  @override
  bool get canConfigureFolder => false;

  @override
  Future<String> describeSource() async => 'Test';

  @override
  Future<MediaAsset> ensureDetails(MediaAsset asset) async => asset;

  @override
  Future<MediaAsset> ensureThumbnail(MediaAsset asset) async => asset;

  @override
  Future<List<MediaAsset>> load({
    MediaFilter filter = const MediaFilter(),
    bool refresh = false,
    void Function(List<MediaAsset> batch)? onBatch,
    void Function(LoadProgress progress)? onProgress,
  }) async =>
      items;

  @override
  Future<String?> materializeOriginal(MediaAsset asset) async => null;

  @override
  Future<bool> isLivePhoto(MediaAsset asset) async => false;

  @override
  Future<String?> materializeLivePhotoVideo(MediaAsset asset) async => null;

  @override
  Future<void> reveal(MediaAsset asset) async {}

  @override
  Future<void> setImagePath(String path) async {}

  @override
  Future<String?> storedImagePath() async => items.isEmpty ? null : '/test';
}

AlbumController _controllerWithBatch(List<MediaAsset> assets) {
  final controller = AlbumController(const _StubLoader());
  controller.master = assets;
  controller.introPhase = IntroPhase.done;
  controller.viewWidth = 800;
  controller.trackExtent = 600;
  controller.viewport.pixelsPerDay = 90;
  final batches = controller.layout(600);
  if (batches.isNotEmpty) {
    controller.viewport.scrollX = batches.first.position.dx - 400;
  }
  controller.panBy(0, viewWidth: 800);
  return controller;
}

List<MediaAsset> _threeAssets() => [
      MediaAsset(
        id: 'p0',
        filePath: '/p0.jpg',
        fileName: 'p0.jpg',
        kind: MediaKind.image,
        createdAt: DateTime(2024, 6, 2, 10, 0),
      ),
      MediaAsset(
        id: 'p1',
        filePath: '/p1.jpg',
        fileName: 'p1.jpg',
        kind: MediaKind.image,
        createdAt: DateTime(2024, 6, 2, 10, 5),
      ),
      MediaAsset(
        id: 'p2',
        filePath: '/p2.jpg',
        fileName: 'p2.jpg',
        kind: MediaKind.image,
        createdAt: DateTime(2024, 6, 2, 10, 10),
      ),
    ];

Widget _buildBoard(AlbumController controller, {bool disableAnimations = true}) {
  return MediaQuery(
    data: MediaQueryData(size: const Size(800, 600), disableAnimations: disableAnimations),
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Scaffold(
        body: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final batches = controller.layout(600);
            return SizedBox(
              width: 800,
              height: 600,
              child: TimelineBoard(
                controller: controller,
                trackHeight: 600,
                viewWidth: 800,
                batches: batches,
              ),
            );
          },
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('TimelineBoard vertical swipe on a batch cycles cover via touch, trackpad, and right-mouse', (tester) async {
    final controller = _controllerWithBatch(_threeAssets());
    addTearDown(controller.dispose);

    await tester.pumpWidget(_buildBoard(controller));
    await tester.pumpAndSettle();

    MediaBatch currentBatch() => controller.layout(600).single;
    expect(currentBatch().topItem?.id, 'p2');
    expect(controller.previewIds, isNull);

    final batchCenter = tester.getCenter(find.byType(BatchStack));

    // 1. Touch swipe up starting on batch -> moves p2 to back, cover becomes p1 (does not open batch).
    final touchUp = await tester.startGesture(batchCenter, pointer: 1, kind: PointerDeviceKind.touch);
    await touchUp.moveBy(const Offset(0, -60));
    await tester.pump();
    await touchUp.up();
    await tester.pumpAndSettle();
    expect(currentBatch().topItem?.id, 'p1');
    expect(controller.previewIds, isNull);

    // 2. macOS trackpad two-finger swipe down starting on batch -> cover becomes p0.
    final trackpad = await tester.startGesture(batchCenter, pointer: 2, kind: PointerDeviceKind.trackpad);
    await tester.pump();
    tester.binding.handlePointerEvent(
      PointerPanZoomUpdateEvent(
        pointer: 2,
        position: batchCenter,
        pan: const Offset(0, 60),
        panDelta: const Offset(0, 60),
      ),
    );
    await tester.pump();
    await trackpad.up();
    await tester.pumpAndSettle();
    expect(currentBatch().topItem?.id, 'p0');

    // 3. Mouse right-button drag up starting on batch -> wraps back to p2.
    final rightDrag = await tester.startGesture(
      batchCenter,
      pointer: 3,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await rightDrag.moveBy(const Offset(0, -60));
    await tester.pump();
    await rightDrag.up();
    await tester.pumpAndSettle();
    expect(currentBatch().topItem?.id, 'p2');

    // 4. Vertical swipe starting OUTSIDE the batch does NOT change cover.
    const outsidePos = Offset(30, 560);
    final outsideSwipe = await tester.startGesture(outsidePos, pointer: 4, kind: PointerDeviceKind.touch);
    await outsideSwipe.moveBy(const Offset(0, -80));
    await tester.pump();
    await outsideSwipe.up();
    await tester.pumpAndSettle();
    expect(currentBatch().topItem?.id, 'p2');
  });

  testWidgets('TimelineBoard animates top card moving behind stack before committing next cover', (tester) async {
    final controller = _controllerWithBatch(_threeAssets());
    addTearDown(controller.dispose);

    await tester.pumpWidget(_buildBoard(controller, disableAnimations: false));
    await tester.pumpAndSettle();

    MediaBatch currentBatch() => controller.layout(600).single;
    expect(currentBatch().topItem?.id, 'p2');

    final batchCenter = tester.getCenter(find.byType(BatchStack));
    final touchUp = await tester.startGesture(batchCenter, pointer: 10, kind: PointerDeviceKind.touch);
    await touchUp.moveBy(const Offset(0, -60));
    await tester.pump();
    await touchUp.up();

    // Mid-animation: BatchStack receives cycleProgress in (0, 1) before cover commits.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 170));
    final midStack = tester.widget<BatchStack>(find.byType(BatchStack));
    expect(midStack.cycleProgress, isNotNull);
    expect(midStack.cycleProgress!, greaterThan(0.0));
    expect(midStack.cycleProgress!, lessThan(1.0));
    expect(currentBatch().topItem?.id, 'p2');

    // Once animation completes, cover commits to p1 and cycleProgress clears.
    await tester.pumpAndSettle();
    expect(currentBatch().topItem?.id, 'p1');
    expect(tester.widget<BatchStack>(find.byType(BatchStack)).cycleProgress, isNull);
  });

  testWidgets('AlbumHomePage invalidates batch layout cache immediately on cover cycle (macOS & iOS)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final assets = _threeAssets();
    final controller = AlbumController(_StubLoader(assets));
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(900, 700), disableAnimations: false),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: AlbumHomePage(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
    controller.introPhase = IntroPhase.done;
    final batches = controller.layout(600);
    controller.viewport.scrollX = batches.single.position.dx - 450;
    controller.panBy(0, viewWidth: 900);
    await tester.pumpAndSettle();

    expect(find.byType(BatchStack), findsOneWidget);
    expect(tester.widget<BatchStack>(find.byType(BatchStack)).batch.topItem?.id, 'p2');
    final masterBefore = controller.master;

    // Simulate macOS trackpad two-finger swipe down on the batch.
    final batchCenter = tester.getCenter(find.byType(BatchStack));
    final tp = await tester.startGesture(batchCenter, pointer: 20, kind: PointerDeviceKind.trackpad);
    await tester.pump();
    tester.binding.handlePointerEvent(
      PointerPanZoomUpdateEvent(
        pointer: 20,
        position: batchCenter,
        pan: const Offset(0, 64),
        panDelta: const Offset(0, 64),
      ),
    );
    await tester.pump();
    await tp.up();

    // Pump frame-by-frame through animation completion: once cycleProgress clears,
    // BatchStack must IMMEDIATELY render 'p1' without reverting or flashing 'p2'.
    var sawCleared = false;
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      final stack = tester.widget<BatchStack>(find.byType(BatchStack));
      if (stack.cycleProgress == null) {
        sawCleared = true;
        expect(stack.batch.topItem?.id, 'p1');
        break;
      }
    }
    expect(sawCleared, isTrue);
    expect(identical(controller.master, masterBefore), isTrue);
    expect(tester.widget<BatchStack>(find.byType(BatchStack)).batch.topItem?.id, 'p1');
  });
}
