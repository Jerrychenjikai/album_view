import 'package:album_viewer/l10n/app_localizations.dart';
import 'package:album_viewer/models/media_asset.dart';
import 'package:album_viewer/timeline/time_resolution.dart';
import 'package:album_viewer/ui/batch_preview.dart';
import 'package:album_viewer/ui/preview/image_preview_stage.dart';
import 'package:album_viewer/ui/preview/video_scrubber_bar.dart';
import 'package:album_viewer/ui/preview/zoomed_media_view.dart';
import 'package:album_viewer/ui/video_playback.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

List<MediaAsset> _assets(int count) {
  return List.generate(
    count,
    (index) => MediaAsset(
      id: 'asset-$index',
      filePath: '/photos/roll/asset-$index.jpg',
      fileName: 'asset-$index.jpg',
      kind: MediaKind.image,
      createdAt: DateTime(2024, 6, 2, 10, index),
      albumName: 'roll',
      width: 3000,
      height: 2000,
    ),
  );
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

void main() {
  testWidgets('trackpad two-finger pan-zoom scrolls batch preview horizontally', (tester) async {
    await tester.pumpWidget(
      _wrap(
        BatchPreview(
          items: _assets(20),
          rows: 1,
          resolution: TimeResolution.day,
          onClose: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final firstCard = find.text('Jun 2  10:00');
    expect(firstCard, findsOneWidget);
    final initialX = tester.getTopLeft(firstCard).dx;

    const center = Offset(400, 300);
    final gesture = await tester.startGesture(
      center,
      kind: PointerDeviceKind.trackpad,
    );
    await tester.pump();
    // Simulate two-finger swipe left on trackpad (panDelta.dx < 0 increases _offset).
    tester.binding.handlePointerEvent(
      const PointerPanZoomUpdateEvent(
        pointer: 1,
        position: center,
        pan: Offset(-320, 0),
        panDelta: Offset(-320, 0),
      ),
    );
    await tester.pump();
    expect(tester.getTopLeft(firstCard).dx, lessThan(initialX));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(firstCard, findsOneWidget);
    final afterPanX = tester.getTopLeft(firstCard).dx;
    expect(afterPanX, lessThan(initialX));
  });

  testWidgets('horizontal PointerScrollEvent scrolls batch preview horizontally', (tester) async {
    await tester.pumpWidget(
      _wrap(
        BatchPreview(
          items: _assets(20),
          rows: 1,
          resolution: TimeResolution.day,
          onClose: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final firstCard = find.text('Jun 2  10:00');
    expect(firstCard, findsOneWidget);
    final initialX = tester.getTopLeft(firstCard).dx;

    const center = Offset(400, 300);
    tester.binding.handlePointerEvent(
      const PointerScrollEvent(
        position: center,
        scrollDelta: Offset(320, 0),
      ),
    );
    await tester.pumpAndSettle();

    final afterScrollX = tester.getTopLeft(firstCard).dx;
    expect(afterScrollX, lessThan(initialX));
  });

  testWidgets('horizontal drag snaps to adjacent photo in swipe direction regardless of distance', (tester) async {
    await tester.pumpWidget(
      _wrap(
        BatchPreview(
          items: _assets(20),
          rows: 1,
          resolution: TimeResolution.day,
          onClose: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final firstCard = find.text('Jun 2  10:00');
    final secondCard = find.text('Jun 2  10:01');
    expect(firstCard, findsOneWidget);
    expect(secondCard, findsOneWidget);

    final initialFirstX = tester.getTopLeft(firstCard).dx;
    final stride = tester.getTopLeft(secondCard).dx - initialFirstX;
    expect(stride, greaterThan(100));

    // Even a small swipe left (15px) snaps forward to the second photo.
    final forward = await tester.startGesture(const Offset(500, 300), pointer: 50, kind: PointerDeviceKind.touch);
    await forward.moveBy(const Offset(-15, 0));
    await tester.pump();
    await forward.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(secondCard).dx, closeTo(initialFirstX, 0.5));

    // Even a small swipe right (15px) snaps back to the first photo.
    final backward = await tester.startGesture(const Offset(300, 300), pointer: 51, kind: PointerDeviceKind.touch);
    await backward.moveBy(const Offset(15, 0));
    await tester.pump();
    await backward.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(firstCard).dx, closeTo(initialFirstX, 0.5));
  });

  Finder zoomedTransform() => find.byWidgetPredicate(
        (w) => w is Transform && w.transform.storage[0] > 0 && w.child is OriginalPhotoView,
      );

  double zoomedScale(WidgetTester tester) {
    final transform = tester.widget<Transform>(zoomedTransform());
    return transform.transform.storage[0];
  }

  Offset zoomedCenter(WidgetTester tester) {
    final positioned = tester.widget<Positioned>(
      find.ancestor(of: zoomedTransform(), matching: find.byType(Positioned)).first,
    );
    return Offset(
      positioned.left! + positioned.width! / 2,
      positioned.top! + positioned.height! / 2,
    );
  }

  Future<void> openFirstPhoto(WidgetTester tester) async {
    await tester.pumpWidget(
      _wrap(
        BatchPreview(
          items: _assets(4),
          rows: 1,
          resolution: TimeResolution.day,
          onClose: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final firstCard = find.text('Jun 2  10:00');
    await tester.tap(firstCard);
    await tester.pumpAndSettle();
    expect(zoomedTransform(), findsOneWidget);
  }

  String zoomedPhotoId(WidgetTester tester) {
    final view = tester.widget<OriginalPhotoView>(find.byType(OriginalPhotoView));
    return view.asset.id;
  }

  testWidgets('mobile photo preview: horizontal swipe reveals preloaded neighbor thumbnail and slides to center', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await openFirstPhoto(tester);
      expect(zoomedPhotoId(tester), 'asset-0');

      // Next neighbor (asset-1) is preloaded off-screen to the right; no left neighbor at index 0.
      expect(find.byKey(const ValueKey('neighbor-pos-asset-1')), findsOneWidget);
      final rightNeighborInitial = tester.getTopLeft(find.byKey(const ValueKey('neighbor-pos-asset-1'))).dx;
      expect(rightNeighborInitial, greaterThan(800));

      // Swiping right at the first photo stays on asset-0.
      final atStart = await tester.startGesture(const Offset(300, 300), pointer: 60, kind: PointerDeviceKind.touch);
      await atStart.moveBy(const Offset(100, 0));
      await tester.pump();
      await atStart.up();
      await tester.pumpAndSettle();
      expect(zoomedPhotoId(tester), 'asset-0');

      // Drag left reveals asset-1's preloaded thumbnail sliding in from the right before release.
      final next1 = await tester.startGesture(const Offset(500, 300), pointer: 61, kind: PointerDeviceKind.touch);
      await next1.moveBy(const Offset(-100, 0));
      await tester.pump();
      final rightNeighborMid = tester.getTopLeft(find.byKey(const ValueKey('neighbor-pos-asset-1'))).dx;
      expect(rightNeighborMid, lessThan(rightNeighborInitial));
      await next1.up();
      await tester.pumpAndSettle();
      expect(zoomedPhotoId(tester), 'asset-1');

      // Now on asset-1: both prev (asset-0) and next (asset-2) thumbnails are preloaded off-screen.
      expect(find.byKey(const ValueKey('neighbor-pos-asset-0')), findsOneWidget);
      expect(find.byKey(const ValueKey('neighbor-pos-asset-2')), findsOneWidget);

      // Swipe left again -> next photo (asset-2).
      final next2 = await tester.startGesture(const Offset(500, 300), pointer: 62, kind: PointerDeviceKind.touch);
      await next2.moveBy(const Offset(-100, 0));
      await tester.pump();
      await next2.up();
      await tester.pumpAndSettle();
      expect(zoomedPhotoId(tester), 'asset-2');

      // Short slow swipe right (< 48px) springs back and stays on asset-2.
      final shortSwipe = await tester.startGesture(const Offset(300, 300), pointer: 63, kind: PointerDeviceKind.touch);
      await shortSwipe.moveBy(const Offset(24, 0));
      await tester.pump(const Duration(milliseconds: 200));
      await shortSwipe.up();
      await tester.pumpAndSettle();
      expect(zoomedPhotoId(tester), 'asset-2');

      // Swipe right -> previous photo (asset-1).
      final prev = await tester.startGesture(const Offset(300, 300), pointer: 64, kind: PointerDeviceKind.touch);
      await prev.moveBy(const Offset(100, 0));
      await tester.pump();
      await prev.up();
      await tester.pumpAndSettle();
      expect(zoomedPhotoId(tester), 'asset-1');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('mobile photo preview: animated swipe slides neighbor to center without snapping old photo back', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(800, 600), disableAnimations: false),
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            home: Scaffold(
              body: BatchPreview(
                items: _assets(4),
                rows: 1,
                resolution: TimeResolution.day,
                onClose: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jun 2  10:00'));
      await tester.pumpAndSettle();
      expect(zoomedPhotoId(tester), 'asset-0');

      final swipe = await tester.startGesture(const Offset(500, 300), pointer: 70, kind: PointerDeviceKind.touch);
      await swipe.moveBy(const Offset(-120, 0));
      await tester.pump();
      final oldCenterBeforeRelease = zoomedCenter(tester).dx;
      await swipe.up();

      // Halfway through the slide animation, the old photo must continue moving LEFT (never jump back right).
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(zoomedCenter(tester).dx, lessThan(oldCenterBeforeRelease));

      // Once settled, asset-1 is centered as the active photo.
      await tester.pumpAndSettle();
      expect(zoomedPhotoId(tester), 'asset-1');
      expect(zoomedCenter(tester).dx, closeTo(400, 1.0));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('desktop photo preview: left/right arrow keys switch to previous/next photo in batch', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await openFirstPhoto(tester);
      expect(zoomedPhotoId(tester), 'asset-0');

      // Left arrow at first photo stays on asset-0.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(zoomedPhotoId(tester), 'asset-0');

      // Right arrow -> asset-1.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(zoomedPhotoId(tester), 'asset-1');

      // Right arrow -> asset-2.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(zoomedPhotoId(tester), 'asset-2');

      // Left arrow -> asset-1.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(zoomedPhotoId(tester), 'asset-1');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('mobile: two-finger pinch zooms and pans, single-finger swipe down exits', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await openFirstPhoto(tester);
      final initialCenter = zoomedCenter(tester);
      expect(zoomedScale(tester), closeTo(1.0, 0.01));

      // Two-finger pinch out + pan right/down simultaneously.
      final f1 = await tester.startGesture(const Offset(350, 300), pointer: 1, kind: PointerDeviceKind.touch);
      final f2 = await tester.startGesture(const Offset(450, 300), pointer: 2, kind: PointerDeviceKind.touch);
      await tester.pump();
      // Spread from 100px to 200px (2x scale) and shift midpoint by (+40, +30).
      await f1.moveTo(const Offset(340, 330));
      await f2.moveTo(const Offset(540, 330));
      await tester.pump();

      expect(zoomedScale(tester), closeTo(2.0, 0.05));
      final pannedCenter = zoomedCenter(tester);
      expect(pannedCenter.dx, closeTo(initialCenter.dx + 40, 2.0));
      expect(pannedCenter.dy, closeTo(initialCenter.dy + 30, 2.0));

      // Lifting one finger then moving the second slightly should NOT dismiss.
      await f1.up();
      await tester.pump();
      await f2.moveBy(const Offset(0, 100));
      await tester.pump();
      await f2.up();
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsOneWidget);

      // Single-finger tap inside photo does NOT exit on mobile.
      await tester.tapAt(const Offset(400, 300));
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsOneWidget);

      // While zoomed in (height exceeds viewport), single-finger drag down pans to the top edge without exiting.
      final panDown = await tester.startGesture(const Offset(400, 150), pointer: 3, kind: PointerDeviceKind.touch);
      await panDown.moveBy(const Offset(0, 260));
      await tester.pump();
      await panDown.up();
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsOneWidget);
      expect(zoomedCenter(tester).dy, greaterThan(pannedCenter.dy + 100));

      // Now already at the top edge (cannot pan down further): short swipe down springs back,
      // and long swipe down (>= 80px) exits even while zoomed in!
      final shortSwipe = await tester.startGesture(const Offset(400, 250), pointer: 4, kind: PointerDeviceKind.touch);
      await shortSwipe.moveBy(const Offset(0, 40));
      await tester.pump();
      await shortSwipe.up();
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsOneWidget);

      final dismissSwipe = await tester.startGesture(const Offset(400, 200), pointer: 5, kind: PointerDeviceKind.touch);
      await dismissSwipe.moveBy(const Offset(0, 120));
      await tester.pump();
      await dismissSwipe.up();
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsNothing);

      // Reopen photo and verify tapping blank area outside photo exits on mobile.
      await tester.tap(find.text('Jun 2  10:00'));
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('mobile batch preview grid: swipe down closes batch preview', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    var closed = false;
    try {
      await tester.pumpWidget(
        _wrap(
          BatchPreview(
            items: _assets(6),
            rows: 1,
            resolution: TimeResolution.day,
            onClose: () => closed = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Short swipe down (< 64px) does not close.
      final shortDown = await tester.startGesture(const Offset(400, 200), pointer: 80, kind: PointerDeviceKind.touch);
      await shortDown.moveBy(const Offset(0, 35));
      await tester.pump();
      await shortDown.up();
      await tester.pumpAndSettle();
      expect(closed, isFalse);

      // Swipe down (>= 64px) closes batch preview.
      final dismissDown = await tester.startGesture(const Offset(400, 200), pointer: 81, kind: PointerDeviceKind.touch);
      await dismissDown.moveBy(const Offset(0, 90));
      await tester.pump();
      await dismissDown.up();
      await tester.pumpAndSettle();
      expect(closed, isTrue);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('desktop: Esc exits photo preview first, then closes batch preview', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    var closed = false;
    try {
      await tester.pumpWidget(
        _wrap(
          BatchPreview(
            items: _assets(4),
            rows: 1,
            resolution: TimeResolution.day,
            onClose: () => closed = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Jun 2  10:00'));
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsOneWidget);
      expect(closed, isFalse);

      // First Esc exits photo preview back to batch grid.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsNothing);
      expect(closed, isFalse);

      // Second Esc closes batch preview.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(closed, isTrue);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('macOS: trackpad two-finger zooms and pans, single-finger press swipe down exits', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await openFirstPhoto(tester);
      final initialCenter = zoomedCenter(tester);

      // Trackpad two-finger pan even at 1x scale.
      const center = Offset(400, 300);
      final trackpad = await tester.startGesture(center, pointer: 10, kind: PointerDeviceKind.trackpad);
      await tester.pump();
      tester.binding.handlePointerEvent(
        const PointerPanZoomUpdateEvent(
          pointer: 10,
          position: center,
          pan: Offset(50, -30),
          panDelta: Offset(50, -30),
          scale: 1.5,
        ),
      );
      await tester.pump();

      expect(zoomedScale(tester), closeTo(1.5, 0.05));
      final movedCenter = zoomedCenter(tester);
      expect(movedCenter.dx, closeTo(initialCenter.dx + 50, 2.0));
      expect(movedCenter.dy, closeTo(initialCenter.dy - 30, 2.0));

      await trackpad.up();
      await tester.pumpAndSettle();

      // Single-finger press down and swipe down does NOT exit on desktop (macOS).
      final pressDrag = await tester.startGesture(
        const Offset(400, 200),
        pointer: 11,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      );
      await pressDrag.moveBy(const Offset(0, 120));
      await tester.pump();
      await pressDrag.up();
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsOneWidget);

      // Single click inside photo exits on macOS (after double-click window).
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(ImagePreviewStage.doubleTapTimeout);
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsNothing);

      // Reopen photo and verify clicking outside photo also exits on macOS.
      await tester.tap(find.text('Jun 2  10:00'));
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('PC: wheel zooms, right-drag pans, click outside exits', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await openFirstPhoto(tester);
      final initialCenter = zoomedCenter(tester);
      expect(zoomedScale(tester), closeTo(1.0, 0.01));

      // Mouse wheel scroll up zooms in.
      const center = Offset(400, 300);
      tester.binding.handlePointerEvent(
        const PointerScrollEvent(
          position: center,
          scrollDelta: Offset(0, -300),
        ),
      );
      await tester.pump();
      expect(zoomedScale(tester), greaterThan(1.4));

      // Right mouse button drag pans the photo.
      final rightDrag = await tester.startGesture(
        center,
        pointer: 20,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await rightDrag.moveBy(const Offset(60, -40));
      await tester.pump();
      await rightDrag.up();
      await tester.pump();

      final pannedCenter = zoomedCenter(tester);
      expect(pannedCenter.dx, closeTo(initialCenter.dx + 60, 2.0));
      expect(pannedCenter.dy, closeTo(initialCenter.dy - 40, 2.0));
      expect(zoomedTransform(), findsOneWidget);

      // Left-button drag does NOT pan and does NOT exit.
      final leftDrag = await tester.startGesture(
        center,
        pointer: 21,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      );
      await leftDrag.moveBy(const Offset(50, 50));
      await tester.pump();
      await leftDrag.up();
      await tester.pump();
      expect(zoomedCenter(tester), equals(pannedCenter));
      expect(zoomedTransform(), findsOneWidget);

      // Left-click inside the photo exits on PC (after double-click window).
      await tester.tapAt(center);
      await tester.pump(ImagePreviewStage.doubleTapTimeout);
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsNothing);

      // Reopen photo and verify clicking outside photo also exits on PC.
      await tester.tap(find.text('Jun 2  10:00'));
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  List<MediaAsset> videoAssets() {
    return [
      MediaAsset(
        id: 'video-0',
        filePath: '/videos/clip-0.mp4',
        fileName: 'clip-0.mp4',
        kind: MediaKind.video,
        duration: const Duration(seconds: 12),
        createdAt: DateTime(2024, 6, 2, 10, 0),
        albumName: 'roll',
        width: 1920,
        height: 1080,
      ),
    ];
  }

  Finder zoomedVideoTransform() => find.byWidgetPredicate(
        (w) => w is Transform && w.transform.storage[0] > 0 && w.child is OriginalVideoView,
      );

  testWidgets('mobile video: single tap toggles play/pause resuming from paused position, scrubber seeks, swipe down exits and resets', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    var resolveCalls = 0;
    final players = <_FakeVideoPlayback>[];
    try {
      await tester.pumpWidget(
        _wrap(
          BatchPreview(
            items: videoAssets(),
            rows: 1,
            resolution: TimeResolution.day,
            onClose: () {},
            resolveOriginal: (asset) async {
              resolveCalls++;
              return asset.filePath;
            },
            videoPlaybackFactory: () {
              final player = _FakeVideoPlayback();
              players.add(player);
              return player;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Grid state: never loads video.
      expect(resolveCalls, 0);
      expect(players, isEmpty);

      // Tap into video: still does NOT load full video until user plays/scrubs.
      await tester.tap(find.text('Jun 2  10:00'));
      await tester.pumpAndSettle();
      expect(zoomedVideoTransform(), findsOneWidget);
      expect(find.byType(VideoScrubberBar), findsOneWidget);
      expect(resolveCalls, 0);
      expect(players, isEmpty);

      // Single tap -> lazily initializes and starts playing (after double-tap window).
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(ImagePreviewStage.doubleTapTimeout);
      expect(resolveCalls, 1);
      expect(players.length, 1);
      expect(players.single.initialized, isTrue);
      expect(players.single.playing, isTrue);
      expect(players.single.playCalls, 1);

      // Double-tap zooms the video to 2x WITHOUT toggling play/pause.
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(ImagePreviewStage.doubleTapTimeout);
      expect(tester.widget<Transform>(zoomedVideoTransform()).transform.storage[0], closeTo(2.0, 0.01));
      expect(players.single.playing, isTrue);
      expect(players.single.pauseCalls, 0);

      // Double-tap again resets zoom to 1x WITHOUT toggling play/pause.
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(ImagePreviewStage.doubleTapTimeout);
      expect(tester.widget<Transform>(zoomedVideoTransform()).transform.storage[0], closeTo(1.0, 0.01));
      expect(players.single.playing, isTrue);
      expect(players.single.pauseCalls, 0);

      // Simulate playback advancing to 5s, then single tap again to pause.
      players.single.advanceTo(const Duration(seconds: 5));
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(ImagePreviewStage.doubleTapTimeout);
      expect(players.single.playing, isFalse);
      expect(players.single.pauseCalls, 1);
      expect(players.single.position, const Duration(seconds: 5));

      // Single tap again -> resumes from 5s (NOT reset to 0).
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(ImagePreviewStage.doubleTapTimeout);
      expect(players.single.playing, isTrue);
      expect(players.single.playCalls, 2);
      expect(players.single.position, const Duration(seconds: 5));

      // Drag progress bar to seek without exiting.
      final scrubberRect = tester.getRect(find.byType(VideoScrubberBar));
      final scrubStart = Offset(scrubberRect.left + scrubberRect.width * 0.5, scrubberRect.center.dy);
      final scrub = await tester.startGesture(scrubStart, pointer: 33, kind: PointerDeviceKind.touch);
      await scrub.moveTo(Offset(scrubberRect.left + scrubberRect.width * 0.75, scrubberRect.center.dy));
      await tester.pump();
      await scrub.up();
      await tester.pump();
      expect(zoomedVideoTransform(), findsOneWidget);
      expect(players.single.seekCalls, greaterThan(0));
      expect(players.single.position.inSeconds, greaterThan(5));

      // Swipe down exits and disposes the player (resetting playback state).
      final swipe = await tester.startGesture(const Offset(400, 200), pointer: 32, kind: PointerDeviceKind.touch);
      await swipe.moveBy(const Offset(0, 120));
      await tester.pump();
      await swipe.up();
      await tester.pumpAndSettle();
      expect(zoomedVideoTransform(), findsNothing);
      expect(players.single.disposed, isTrue);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('desktop video: spacebar toggles play/pause resuming from paused position, scrubber seeks, click outside exits', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    var resolveCalls = 0;
    final players = <_FakeVideoPlayback>[];
    try {
      await tester.pumpWidget(
        _wrap(
          BatchPreview(
            items: videoAssets(),
            rows: 1,
            resolution: TimeResolution.day,
            onClose: () {},
            resolveOriginal: (asset) async {
              resolveCalls++;
              return asset.filePath;
            },
            videoPlaybackFactory: () {
              final player = _FakeVideoPlayback();
              players.add(player);
              return player;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Open video: not loaded yet.
      await tester.tap(find.text('Jun 2  10:00'));
      await tester.pumpAndSettle();
      expect(zoomedVideoTransform(), findsOneWidget);
      expect(find.byType(VideoScrubberBar), findsOneWidget);
      expect(resolveCalls, 0);
      expect(players, isEmpty);

      // Press Space -> lazily loads and plays.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(resolveCalls, 1);
      expect(players.length, 1);
      expect(players.single.playing, isTrue);
      expect(players.single.playCalls, 1);

      // Advance to 4s and press Space -> pauses at 4s.
      players.single.advanceTo(const Duration(seconds: 4));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(players.single.playing, isFalse);
      expect(players.single.pauseCalls, 1);
      expect(players.single.position, const Duration(seconds: 4));

      // Press Space again -> resumes from 4s.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(players.single.playing, isTrue);
      expect(players.single.playCalls, 2);
      expect(players.single.position, const Duration(seconds: 4));

      // Drag progress bar on desktop -> seeks without exiting.
      final scrubberRect = tester.getRect(find.byType(VideoScrubberBar));
      final scrub = await tester.startGesture(
        Offset(scrubberRect.left + scrubberRect.width * 0.5, scrubberRect.center.dy),
        pointer: 41,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      );
      await scrub.moveTo(Offset(scrubberRect.left + scrubberRect.width * 0.8, scrubberRect.center.dy));
      await tester.pump();
      await scrub.up();
      await tester.pump();
      expect(zoomedVideoTransform(), findsOneWidget);
      expect(players.single.seekCalls, greaterThan(0));

      // Click inside video exits and disposes player on desktop (after double-click window).
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(ImagePreviewStage.doubleTapTimeout);
      await tester.pumpAndSettle();
      expect(zoomedVideoTransform(), findsNothing);
      expect(players.single.disposed, isTrue);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('mobile photo preview: double-tap zooms to 2x at focal point and resets to 1x', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await openFirstPhoto(tester);
      final initialCenter = zoomedCenter(tester);
      expect(zoomedScale(tester), closeTo(1.0, 0.01));

      // Double-tap off-center zooms to 2x anchored at the tapped point.
      const tapPos = Offset(480, 260);
      await tester.tapAt(tapPos);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(tapPos);
      await tester.pumpAndSettle();

      expect(zoomedTransform(), findsOneWidget);
      expect(zoomedScale(tester), closeTo(2.0, 0.01));
      final zoomedPos = zoomedCenter(tester);
      expect(zoomedPos.dx, closeTo(initialCenter.dx - 80, 2.0));
      expect(zoomedPos.dy, closeTo(initialCenter.dy + 40, 2.0));

      // Double-tap again resets zoom and pan back to 1x / center.
      await tester.tapAt(tapPos);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(tapPos);
      await tester.pumpAndSettle();

      expect(zoomedScale(tester), closeTo(1.0, 0.01));
      expect(zoomedCenter(tester).dx, closeTo(initialCenter.dx, 1.0));
      expect(zoomedCenter(tester).dy, closeTo(initialCenter.dy, 1.0));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('desktop photo preview: left double-click toggles 2x zoom and reset without exiting', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await openFirstPhoto(tester);
      final initialCenter = zoomedCenter(tester);
      expect(zoomedScale(tester), closeTo(1.0, 0.01));

      // Right-button double-click does NOT zoom.
      const clickPos = Offset(440, 300);
      await tester.tapAt(clickPos, buttons: kSecondaryMouseButton);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(clickPos, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      expect(zoomedScale(tester), closeTo(1.0, 0.01));

      // Left-button double-click zooms to 2x without exiting.
      await tester.tapAt(clickPos, buttons: kPrimaryMouseButton);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(clickPos, buttons: kPrimaryMouseButton);
      await tester.pump(ImagePreviewStage.doubleTapTimeout);
      await tester.pumpAndSettle();

      expect(zoomedTransform(), findsOneWidget);
      expect(zoomedScale(tester), closeTo(2.0, 0.01));
      expect(zoomedCenter(tester).dx, closeTo(initialCenter.dx - 40, 2.0));

      // Left-button double-click again resets to 1x and center.
      await tester.tapAt(clickPos, buttons: kPrimaryMouseButton);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(clickPos, buttons: kPrimaryMouseButton);
      await tester.pump(ImagePreviewStage.doubleTapTimeout);
      await tester.pumpAndSettle();

      expect(zoomedTransform(), findsOneWidget);
      expect(zoomedScale(tester), closeTo(1.0, 0.01));
      expect(zoomedCenter(tester).dx, closeTo(initialCenter.dx, 1.0));
      expect(zoomedCenter(tester).dy, closeTo(initialCenter.dy, 1.0));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('mobile photo preview: per-axis pan bounds, edge damping, and edge-to-swipe handoff', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      // Wide 2.5:1 photos: at 1.3x scale, width exceeds 800px (736*1.3=956.8, maxX=78.4)
      // while height stays within 600px (294.4*1.3=382.7, maxY=0).
      final wideAssets = List.generate(
        3,
        (i) => MediaAsset(
          id: 'wide-$i',
          filePath: '/photos/wide-$i.jpg',
          fileName: 'wide-$i.jpg',
          kind: MediaKind.image,
          createdAt: DateTime(2024, 6, 2, 10, i),
          albumName: 'roll',
          width: 2500,
          height: 1000,
        ),
      );
      await tester.pumpWidget(
        _wrap(
          BatchPreview(
            items: wideAssets,
            rows: 1,
            resolution: TimeResolution.day,
            onClose: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jun 2  10:00'));
      await tester.pumpAndSettle();
      expect(zoomedPhotoId(tester), 'wide-0');
      final initialCenter = zoomedCenter(tester);

      // Pinch to 1.3x: only X exceeds viewport, Y does not.
      final f1 = await tester.startGesture(const Offset(350, 300), pointer: 90, kind: PointerDeviceKind.touch);
      final f2 = await tester.startGesture(const Offset(450, 300), pointer: 91, kind: PointerDeviceKind.touch);
      await tester.pump();
      await f1.moveTo(const Offset(335, 300));
      await f2.moveTo(const Offset(465, 300));
      await tester.pump();
      await f1.up();
      await f2.up();
      await tester.pump();
      expect(zoomedScale(tester), closeTo(1.3, 0.02));

      // Diagonal single-finger pan: X pans freely, Y stays locked at initialCenter.dy (maxY == 0).
      final pan1 = await tester.startGesture(const Offset(400, 300), pointer: 92, kind: PointerDeviceKind.touch);
      await pan1.moveBy(const Offset(-50, 40));
      await tester.pump();
      expect(zoomedCenter(tester).dx, closeTo(initialCenter.dx - 50, 2.0));
      expect(zoomedCenter(tester).dy, closeTo(initialCenter.dy, 0.5));

      // Continuing past the leftmost allowed edge (-78.4) in the same pan gesture
      // applies rubber-band damping and stays on wide-0, then springs back to -78.4 on release.
      await pan1.moveBy(const Offset(-150, 0));
      await tester.pump();
      expect(zoomedPhotoId(tester), 'wide-0');
      // Damped overshoot is strictly less than raw -200.
      expect(zoomedCenter(tester).dx, greaterThan(initialCenter.dx - 160));
      expect(zoomedCenter(tester).dx, lessThan(initialCenter.dx - 78.4));
      await pan1.up();
      await tester.pumpAndSettle();
      expect(zoomedPhotoId(tester), 'wide-0');
      expect(zoomedCenter(tester).dx, closeTo(initialCenter.dx - 78.4, 1.5));

      // Now that the image is ALREADY at the leftmost allowed edge, pulling left again
      // hands off to horizontal page swipe and switches to wide-1!
      final edgeSwipe = await tester.startGesture(const Offset(500, 300), pointer: 93, kind: PointerDeviceKind.touch);
      await edgeSwipe.moveBy(const Offset(-100, 0));
      await tester.pump();
      await edgeSwipe.up();
      await tester.pumpAndSettle();
      expect(zoomedPhotoId(tester), 'wide-1');
      expect(zoomedScale(tester), closeTo(1.0, 0.01));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('macOS: trackpad two-finger swipe switches photos, swipe down exits, and right-drag pans', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await openFirstPhoto(tester);
      expect(zoomedPhotoId(tester), 'asset-0');
      const center = Offset(400, 300);

      // Trackpad two-finger swipe left -> next photo (asset-1).
      final tpLeft = await tester.startGesture(center, pointer: 101, kind: PointerDeviceKind.trackpad);
      await tester.pump();
      tester.binding.handlePointerEvent(
        const PointerPanZoomUpdateEvent(
          pointer: 101,
          position: center,
          pan: Offset(-100, 0),
          panDelta: Offset(-100, 0),
        ),
      );
      await tester.pump();
      await tpLeft.up();
      await tester.pumpAndSettle();
      expect(zoomedPhotoId(tester), 'asset-1');

      // Trackpad two-finger swipe right -> previous photo (asset-0).
      final tpRight = await tester.startGesture(center, pointer: 102, kind: PointerDeviceKind.trackpad);
      await tester.pump();
      tester.binding.handlePointerEvent(
        const PointerPanZoomUpdateEvent(
          pointer: 102,
          position: center,
          pan: Offset(100, 0),
          panDelta: Offset(100, 0),
        ),
      );
      await tester.pump();
      await tpRight.up();
      await tester.pumpAndSettle();
      expect(zoomedPhotoId(tester), 'asset-0');

      // External mouse on macOS: wheel zoom + right-button drag pan works on macOS too.
      final initialCenter = zoomedCenter(tester);
      tester.binding.handlePointerEvent(
        const PointerScrollEvent(position: center, scrollDelta: Offset(0, -300)),
      );
      await tester.pump();
      expect(zoomedScale(tester), greaterThan(1.4));

      final rightDrag = await tester.startGesture(
        center,
        pointer: 103,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await rightDrag.moveBy(const Offset(50, -30));
      await tester.pump();
      await rightDrag.up();
      await tester.pumpAndSettle();
      expect(zoomedCenter(tester).dx, closeTo(initialCenter.dx + 50, 2.0));
      expect(zoomedCenter(tester).dy, closeTo(initialCenter.dy - 30, 2.0));

      // Reset zoom with left double-click, then verify trackpad two-finger swipe down exits.
      await tester.tapAt(center, buttons: kPrimaryMouseButton);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(center, buttons: kPrimaryMouseButton);
      await tester.pumpAndSettle();
      expect(zoomedScale(tester), closeTo(1.0, 0.01));

      final tpDown = await tester.startGesture(center, pointer: 104, kind: PointerDeviceKind.trackpad);
      await tester.pump();
      tester.binding.handlePointerEvent(
        const PointerPanZoomUpdateEvent(
          pointer: 104,
          position: center,
          pan: Offset(0, 110),
          panDelta: Offset(0, 110),
        ),
      );
      await tester.pump();
      await tpDown.up();
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('macOS batch preview grid: trackpad two-finger swipe down closes batch preview', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    var closed = false;
    try {
      await tester.pumpWidget(
        _wrap(
          BatchPreview(
            items: _assets(6),
            rows: 1,
            resolution: TimeResolution.day,
            onClose: () => closed = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      const center = Offset(400, 300);
      // Short two-finger swipe down (< 64px) does not close.
      final shortDown = await tester.startGesture(center, pointer: 110, kind: PointerDeviceKind.trackpad);
      await tester.pump();
      tester.binding.handlePointerEvent(
        const PointerPanZoomUpdateEvent(
          pointer: 110,
          position: center,
          pan: Offset(0, 35),
          panDelta: Offset(0, 35),
        ),
      );
      await tester.pump();
      await shortDown.up();
      await tester.pumpAndSettle();
      expect(closed, isFalse);

      // Two-finger swipe down (>= 64px) closes batch preview.
      final dismissDown = await tester.startGesture(center, pointer: 111, kind: PointerDeviceKind.trackpad);
      await tester.pump();
      tester.binding.handlePointerEvent(
        const PointerPanZoomUpdateEvent(
          pointer: 111,
          position: center,
          pan: Offset(0, 90),
          panDelta: Offset(0, 90),
        ),
      );
      await tester.pump();
      await dismissDown.up();
      await tester.pumpAndSettle();
      expect(closed, isTrue);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('mobile Live Photo shows distinction only in full preview and plays on tap without scrubber bar', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final players = <_FakeVideoPlayback>[];
    final checkedIds = <String>[];
    final resolvedLiveIds = <String>[];
    try {
      await tester.pumpWidget(
        _wrap(
          BatchPreview(
            items: _assets(3),
            rows: 1,
            resolution: TimeResolution.day,
            onClose: () {},
            checkLivePhoto: (asset) async {
              checkedIds.add(asset.id);
              return asset.id == 'asset-0';
            },
            resolveLivePhotoVideo: (asset) async {
              resolvedLiveIds.add(asset.id);
              return '/tmp/${asset.id}.mov';
            },
            videoPlaybackFactory: () {
              final player = _FakeVideoPlayback();
              players.add(player);
              return player;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // In grid view, no Live Photo distinction is shown and no probe is run.
      expect(find.byType(LivePhotoBadge), findsNothing);
      expect(checkedIds, isEmpty);

      // Tap the first card (asset-0, a Live Photo) to open full preview.
      await tester.tap(find.text('Jun 2  10:00'));
      await tester.pumpAndSettle();

      expect(checkedIds, ['asset-0']);
      expect(find.byType(LivePhotoBadge), findsOneWidget);
      expect(find.textContaining('Tap to play Live Photo'), findsOneWidget);
      // No progress bar for Live Photos before or during playback.
      expect(find.byType(VideoScrubberBar), findsNothing);
      expect(players, isEmpty);

      // Single-tap on the Live Photo plays the paired video without showing a scrubber bar.
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(ImagePreviewStage.doubleTapTimeout + const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(resolvedLiveIds, ['asset-0']);
      expect(players.length, 1);
      expect(players.first.initializedPath, '/tmp/asset-0.mov');
      expect(players.first.playCalls, 1);
      expect(players.first.playing, isTrue);
      expect(find.byType(VideoScrubberBar), findsNothing);

      // Single-tap again pauses playback.
      await tester.tapAt(const Offset(400, 300));
      await tester.pump(ImagePreviewStage.doubleTapTimeout + const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(players.first.pauseCalls, 1);
      expect(players.first.playing, isFalse);

      // Swipe left to asset-1 (not a Live Photo): disposes player and hides LIVE badge.
      await tester.fling(find.byType(ImagePreviewStage), const Offset(-320, 0), 900);
      await tester.pumpAndSettle();

      expect(players.first.disposed, isTrue);
      expect(checkedIds, ['asset-0', 'asset-1']);
      expect(find.byType(LivePhotoBadge), findsNothing);
      expect(find.byType(VideoScrubberBar), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('desktop preview ignores Live Photo callbacks and exits on single click', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    var checkCalls = 0;
    try {
      await tester.pumpWidget(
        _wrap(
          BatchPreview(
            items: _assets(2),
            rows: 1,
            resolution: TimeResolution.day,
            onClose: () {},
            checkLivePhoto: (_) async {
              checkCalls++;
              return true;
            },
            resolveLivePhotoVideo: (_) async => '/tmp/live.mov',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Jun 2  10:00'));
      await tester.pumpAndSettle();

      expect(checkCalls, 0);
      expect(find.byType(LivePhotoBadge), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

class _FakeVideoPlayback extends VideoPlayback {
  bool _initialized = false;
  bool _playing = false;
  bool _disposed = false;
  Duration _position = Duration.zero;
  int playCalls = 0;
  int pauseCalls = 0;
  int seekCalls = 0;
  String? initializedPath;

  bool get disposed => _disposed;

  void advanceTo(Duration pos) {
    _position = pos;
    notifyListeners();
  }

  @override
  bool get initialized => _initialized;

  @override
  bool get playing => _playing;

  @override
  bool get loading => false;

  @override
  String? get error => null;

  @override
  Duration get position => _position;

  @override
  Duration get duration => const Duration(seconds: 12);

  @override
  double get aspectRatio => 16 / 9;

  @override
  Future<void> initialize(String path) async {
    initializedPath = path;
    _initialized = true;
    notifyListeners();
  }

  @override
  Future<void> play() async {
    playCalls++;
    _playing = true;
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    _playing = false;
    notifyListeners();
  }

  @override
  Future<void> seekTo(Duration position) async {
    seekCalls++;
    _position = position;
    notifyListeners();
  }

  @override
  Widget buildView(BuildContext context) => const ColoredBox(color: Colors.black);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
