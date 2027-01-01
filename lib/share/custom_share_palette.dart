import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:image/image.dart' as img;

const List<Color> _fallbackPalette = [
  Color(0xFFF7F5F0),
  Color(0xFFD9CDB4),
  Color(0xFFB59262),
  Color(0xFF4A3424),
  Color(0xFF1F1B18),
];

/// Extracts [count] distinct theme colors from encoded image [bytes] using
/// deterministic farthest-point k-means++ clustering on a downsampled grid.
///
/// Always returns exactly [count] colors (padding with tasteful neutrals only
/// if the image contains fewer than [count] distinct colors, e.g. solid fill).
List<Color> extractBackgroundThemeColors(Uint8List bytes, {int count = 5}) {
  if (bytes.isEmpty || count <= 0) return _fallbackPalette.take(count).toList();
  final decoded = img.decodeImage(bytes);
  if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
    return _fallbackPalette.take(count).toList();
  }

  // Downsample to <= 40x40 (~1600 pixels max) for sub-10ms extraction.
  final maxDim = math.max(decoded.width, decoded.height);
  final sample = maxDim > 40
      ? img.copyResize(
          decoded,
          width: decoded.width >= decoded.height ? 40 : math.max(1, (decoded.width * 40 / maxDim).round()),
          height: decoded.height > decoded.width ? 40 : math.max(1, (decoded.height * 40 / maxDim).round()),
        )
      : decoded;

  final pixels = <(double r, double g, double b)>[];
  for (var y = 0; y < sample.height; y++) {
    for (var x = 0; x < sample.width; x++) {
      final p = sample.getPixel(x, y);
      pixels.add((p.r.toDouble(), p.g.toDouble(), p.b.toDouble()));
    }
  }
  if (pixels.isEmpty) return _fallbackPalette.take(count).toList();

  double distSq((double, double, double) a, (double, double, double) b) {
    final dr = a.$1 - b.$1;
    final dg = a.$2 - b.$2;
    final db = a.$3 - b.$3;
    return dr * dr + dg * dg + db * db;
  }

  // Deterministic k-means++ seeding: start with mean-closest pixel, then pick
  // the farthest pixel from existing centroids for strong visual diversity.
  var meanR = 0.0;
  var meanG = 0.0;
  var meanB = 0.0;
  for (final px in pixels) {
    meanR += px.$1;
    meanG += px.$2;
    meanB += px.$3;
  }
  final mean = (meanR / pixels.length, meanG / pixels.length, meanB / pixels.length);
  var first = pixels.first;
  var firstBest = distSq(first, mean);
  for (final px in pixels) {
    final d = distSq(px, mean);
    if (d < firstBest) {
      firstBest = d;
      first = px;
    }
  }

  final centroids = <(double, double, double)>[first];
  while (centroids.length < count) {
    var bestPx = pixels.first;
    var bestDist = -1.0;
    for (final px in pixels) {
      var nearest = double.infinity;
      for (final c in centroids) {
        final d = distSq(px, c);
        if (d < nearest) nearest = d;
      }
      if (nearest > bestDist) {
        bestDist = nearest;
        bestPx = px;
      }
    }
    if (bestDist < 12.0) break; // Image has fewer distinct colors than `count`.
    centroids.add(bestPx);
  }

  final k = centroids.length;
  final counts = List<int>.filled(k, 0);
  for (var iter = 0; iter < 10; iter++) {
    final sumR = List<double>.filled(k, 0);
    final sumG = List<double>.filled(k, 0);
    final sumB = List<double>.filled(k, 0);
    counts.fillRange(0, k, 0);
    for (final px in pixels) {
      var bestIdx = 0;
      var bestD = distSq(px, centroids[0]);
      for (var j = 1; j < k; j++) {
        final d = distSq(px, centroids[j]);
        if (d < bestD) {
          bestD = d;
          bestIdx = j;
        }
      }
      sumR[bestIdx] += px.$1;
      sumG[bestIdx] += px.$2;
      sumB[bestIdx] += px.$3;
      counts[bestIdx]++;
    }
    var moved = false;
    for (var j = 0; j < k; j++) {
      if (counts[j] == 0) continue;
      final next = (sumR[j] / counts[j], sumG[j] / counts[j], sumB[j] / counts[j]);
      if (distSq(next, centroids[j]) > 0.5) moved = true;
      centroids[j] = next;
    }
    if (!moved) break;
  }

  // Sort clusters by population (most prominent theme color first).
  final order = List<int>.generate(k, (i) => i)..sort((a, b) => counts[b].compareTo(counts[a]));
  final result = <Color>[
    for (final idx in order)
      if (counts[idx] > 0)
        Color.fromARGB(
          255,
          centroids[idx].$1.round().clamp(0, 255),
          centroids[idx].$2.round().clamp(0, 255),
          centroids[idx].$3.round().clamp(0, 255),
        ),
  ];

  for (final fb in _fallbackPalette) {
    if (result.length >= count) break;
    if (!result.any((c) => c.toARGB32() == fb.toARGB32())) {
      result.add(fb);
    }
  }
  return result.take(count).toList();
}
