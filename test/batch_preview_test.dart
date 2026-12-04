import 'package:album_viewer/l10n/app_localizations.dart';
import 'package:album_viewer/models/media_asset.dart';
import 'package:album_viewer/timeline/time_resolution.dart';
import 'package:album_viewer/ui/batch_preview.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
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
}
