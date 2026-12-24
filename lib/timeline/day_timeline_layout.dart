import 'dart:math' as math;
import 'dart:ui';

import '../models/media_asset.dart';
import '../models/media_batch.dart';
import 'day_number.dart';
import 'time_resolution.dart';
import 'timeline_metrics.dart';

/// Chronological arrangement. The bucket size follows the horizontal scale.
enum ArrangeMode { time }

class DayTimelineLayout {
  const DayTimelineLayout._();

  /// Generated once per app launch so lane choices have variety across launches
  /// while staying stable within a single session.
  static final int defaultSeed = math.Random().nextInt(0x7fffffff);

  static List<MediaBatch> arrange({
    required List<MediaAsset> assets,
    required double trackCrossExtent,
    required double pixelsPerDay,
    required Map<String, int> topIndex,
    ArrangeMode mode = ArrangeMode.time,
    TimeResolution? resolution,
    int? seed,
  }) {
    if (mode != ArrangeMode.time) {
      throw UnsupportedError('目前只实现了按时间排列。');
    }
    final scale = pixelsPerDay <= 0 ? 1.0 : pixelsPerDay;
    final active = resolution ?? TimeScale.resolutionFor(scale, trackCrossExtent);
    final layoutSeed = seed ?? defaultSeed;

    final groups = <String, List<MediaAsset>>{};
    final buckets = <String, TimeBucket>{};
    for (final asset in assets) {
      final bucket = bucketFor(asset.createdAt.toLocal(), active);
      groups.putIfAbsent(bucket.id, () => <MediaAsset>[]).add(asset);
      buckets[bucket.id] = bucket;
    }

    final keys = groups.keys.toList()..sort((a, b) => buckets[a]!.centerDays.compareTo(buckets[b]!.centerDays));
    final lanes = TimelineMetrics.laneCount(trackCrossExtent);
    final count = keys.length;
    final laneHeight = lanes == 0 ? trackCrossExtent : trackCrossExtent / lanes;

    final assignedLanes = _assignLanesRightToLeft(
      keys: keys,
      buckets: buckets,
      scale: scale,
      lanes: lanes,
      seed: layoutSeed,
    );

    final batches = <MediaBatch>[];
    for (var index = 0; index < count; index++) {
      final key = keys[index];
      final bucket = buckets[key]!;
      final items = [...groups[key]!]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      final x = bucket.centerDays * scale;
      final lane = assignedLanes[index];
      final slack = (laneHeight - TimelineMetrics.footprintHeight).clamp(0.0, 10000.0).toDouble();
      final jitter = (unitHash(key) - 0.5) * slack * 0.55;
      final y = (lane + 0.5) * laneHeight + jitter;
      final storedTop = topIndex[key] ?? (items.length - 1);
      final rotation = (unitHash('$key-rot') - 0.5) * 2 * TimelineMetrics.rotationLimit;
      batches.add(
        MediaBatch(
          id: key,
          items: List<MediaAsset>.unmodifiable(items),
          position: Offset(x, y),
          topIndex: storedTop,
          rotation: rotation,
          lane: lane,
          label: bucket.label,
          timeRangeStart: bucket.start,
          timeRangeEnd: bucket.end,
        ),
      );
    }
    return batches;
  }

  /// Assigns lanes from right (newest) to left (oldest) so scanning older
  /// photos onto the left keeps existing rightmost batches anchored.
  /// When multiple lanes are available, picks one deterministically from
  /// [seed] and the bucket key.
  static List<int> _assignLanesRightToLeft({
    required List<String> keys,
    required Map<String, TimeBucket> buckets,
    required double scale,
    required int lanes,
    required int seed,
  }) {
    final count = keys.length;
    final assigned = List<int>.filled(count, 0);
    if (lanes <= 1 || count == 0) return assigned;

    final leftmostInLane = List<double>.filled(lanes, double.infinity);
    final preferredGap = TimelineMetrics.footprintWidth + TimelineMetrics.horizontalGap;
    final minGap = TimelineMetrics.footprintWidth;

    for (var index = count - 1; index >= 0; index--) {
      final key = keys[index];
      final x = buckets[key]!.centerDays * scale;
      final lane = _pickLane(
        lanes: lanes,
        x: x,
        leftmostInLane: leftmostInLane,
        preferredGap: preferredGap,
        minGap: minGap,
        key: key,
        seed: seed,
      );
      assigned[index] = lane;
      leftmostInLane[lane] = x;
    }
    return assigned;
  }

  static int _pickLane({
    required int lanes,
    required double x,
    required List<double> leftmostInLane,
    required double preferredGap,
    required double minGap,
    required String key,
    required int seed,
  }) {
    final candidates = <int>[];
    for (var lane = 0; lane < lanes; lane++) {
      if (leftmostInLane[lane] - x >= preferredGap) {
        candidates.add(lane);
      }
    }
    if (candidates.isEmpty) {
      for (var lane = 0; lane < lanes; lane++) {
        if (leftmostInLane[lane] - x >= minGap) {
          candidates.add(lane);
        }
      }
    }
    if (candidates.isEmpty) {
      var bestGap = double.negativeInfinity;
      for (var lane = 0; lane < lanes; lane++) {
        final gap = leftmostInLane[lane] - x;
        if (gap > bestGap) bestGap = gap;
      }
      for (var lane = 0; lane < lanes; lane++) {
        if (leftmostInLane[lane] - x >= bestGap - 1e-6) {
          candidates.add(lane);
        }
      }
    }
    if (candidates.length == 1) return candidates.first;
    final pick = unitHash('$seed:$key:lane');
    final idx = (pick * candidates.length).floor().clamp(0, candidates.length - 1);
    return candidates[idx];
  }
}