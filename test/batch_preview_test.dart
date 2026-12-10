import 'package:album_viewer/l10n/app_localizations.dart';
import 'package:album_viewer/models/media_asset.dart';
import 'package:album_viewer/timeline/time_resolution.dart';
import 'package:album_viewer/ui/batch_preview.dart';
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

      // Single-finger tap does NOT exit on mobile.
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsOneWidget);

      // Single-finger short swipe down (< 80px) springs back and stays open.
      final shortSwipe = await tester.startGesture(const Offset(400, 250), pointer: 3, kind: PointerDeviceKind.touch);
      await shortSwipe.moveBy(const Offset(0, 40));
      await tester.pump();
      await shortSwipe.up();
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsOneWidget);

      // Single-finger swipe down (>= 80px) exits.
      final dismissSwipe = await tester.startGesture(const Offset(400, 200), pointer: 4, kind: PointerDeviceKind.touch);
      await dismissSwipe.moveBy(const Offset(0, 120));
      await tester.pump();
      await dismissSwipe.up();
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsNothing);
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

      // Single click without swipe down does NOT exit on macOS.
      await tester.tapAt(const Offset(400, 300));
      await tester.pumpAndSettle();
      expect(zoomedTransform(), findsOneWidget);

      // Single-finger press down and swipe down exits.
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
      expect(zoomedTransform(), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('PC: wheel zooms, right-drag pans, left-click exits', (tester) async {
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

      // Left-click (even inside the photo) exits.
      await tester.tapAt(center);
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

  testWidgets('mobile video: lazy loads only on long-press, plays from start while held, pauses on release', (tester) async {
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

      // Tap into video: still does NOT load full video until user holds to play.
      await tester.tap(find.text('Jun 2  10:00'));
      await tester.pumpAndSettle();
      expect(zoomedVideoTransform(), findsOneWidget);
      expect(resolveCalls, 0);
      expect(players, isEmpty);

      // Long-press motionless -> lazily initializes and plays from start.
      final hold = await tester.startGesture(const Offset(400, 300), pointer: 30, kind: PointerDeviceKind.touch);
      await tester.pump(const Duration(milliseconds: 260));
      await tester.pump();
      expect(resolveCalls, 1);
      expect(players.length, 1);
      expect(players.single.initialized, isTrue);
      expect(players.single.playing, isTrue);
      expect(players.single.playFromStartCalls, 1);

      // Releasing finger pauses video without exiting.
      await hold.up();
      await tester.pump();
      expect(players.single.playing, isFalse);
      expect(players.single.pauseCalls, 1);
      expect(zoomedVideoTransform(), findsOneWidget);

      // Holding again replays from start without creating a new player.
      final hold2 = await tester.startGesture(const Offset(400, 300), pointer: 31, kind: PointerDeviceKind.touch);
      await tester.pump(const Duration(milliseconds: 260));
      await tester.pump();
      expect(players.length, 1);
      expect(players.single.playing, isTrue);
      expect(players.single.playFromStartCalls, 2);
      await hold2.up();
      await tester.pump();
      expect(players.single.playing, isFalse);

      // Swipe down exits and disposes the player.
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

  testWidgets('desktop video: spacebar plays from start, pauses, replays, and exit disposes player', (tester) async {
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
      expect(resolveCalls, 0);
      expect(players, isEmpty);

      // Press Space -> lazily loads and plays from start.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(resolveCalls, 1);
      expect(players.length, 1);
      expect(players.single.playing, isTrue);
      expect(players.single.playFromStartCalls, 1);

      // Press Space while playing -> pauses.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(players.single.playing, isFalse);
      expect(players.single.pauseCalls, 1);

      // Press Space again -> replays from start.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.pump();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(players.single.playing, isTrue);
      expect(players.single.playFromStartCalls, 2);

      // Press down and swipe down on macOS exits and disposes player.
      final drag = await tester.startGesture(
        const Offset(400, 200),
        pointer: 40,
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryMouseButton,
      );
      await drag.moveBy(const Offset(0, 120));
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      expect(zoomedVideoTransform(), findsNothing);
      expect(players.single.disposed, isTrue);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

class _FakeVideoPlayback extends VideoPlayback {
  bool _initialized = false;
  bool _playing = false;
  bool _disposed = false;
  int playFromStartCalls = 0;
  int pauseCalls = 0;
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
  Duration get position => const Duration(seconds: 2);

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
  Future<void> playFromStart() async {
    playFromStartCalls++;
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
  Widget buildView(BuildContext context) => const ColoredBox(color: Colors.black);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
