import 'package:flutter/material.dart';

import '../../models/media_asset.dart';
import '../../theme/app_theme.dart';
import '../video_playback.dart';

/// Scrubbable progress bar + play/pause button shown at the bottom of an
/// opened video on both desktop and mobile.
class VideoScrubberBar extends StatefulWidget {
  final MediaAsset asset;
  final VideoPlayback? playback;
  final VoidCallback onTogglePlay;
  final ValueChanged<Duration> onSeek;

  const VideoScrubberBar({
    super.key,
    required this.asset,
    required this.playback,
    required this.onTogglePlay,
    required this.onSeek,
  });

  @override
  State<VideoScrubberBar> createState() => _VideoScrubberBarState();
}

class _VideoScrubberBarState extends State<VideoScrubberBar> {
  double? _dragFraction;

  Duration get _total {
    final p = widget.playback;
    if (p != null && p.initialized && p.duration > Duration.zero) {
      return p.duration;
    }
    return widget.asset.duration ?? Duration.zero;
  }

  Duration get _position {
    final total = _total;
    final drag = _dragFraction;
    if (drag != null && total > Duration.zero) {
      return Duration(milliseconds: (total.inMilliseconds * drag).round());
    }
    final p = widget.playback;
    if (p != null && p.initialized) return p.position;
    return Duration.zero;
  }

  double get _fraction {
    final drag = _dragFraction;
    if (drag != null) return drag.clamp(0.0, 1.0).toDouble();
    final totalMs = _total.inMilliseconds;
    if (totalMs <= 0) return 0;
    return (_position.inMilliseconds / totalMs).clamp(0.0, 1.0).toDouble();
  }

  void _scrubTo(double localDx, double width, {required bool commit}) {
    if (width <= 0) return;
    final totalMs = _total.inMilliseconds;
    if (totalMs <= 0) return;
    final frac = (localDx / width).clamp(0.0, 1.0).toDouble();
    setState(() => _dragFraction = commit ? null : frac);
    widget.onSeek(Duration(milliseconds: (totalMs * frac).round()));
  }

  String _format(Duration d) {
    final total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final m = total ~/ 60;
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final playing = widget.playback?.playing ?? false;
    final total = _total;
    final pos = _position;
    final fraction = _fraction;

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xCC1A1612),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: DeskColors.line),
      ),
      child: Row(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTogglePlay,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Icon(
                playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 18,
                color: DeskColors.paper,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            _format(pos),
            style: const TextStyle(
              color: DeskColors.paper,
              fontSize: 11,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _scrubTo(d.localPosition.dx, width, commit: true),
                  onHorizontalDragStart: (d) => _scrubTo(d.localPosition.dx, width, commit: false),
                  onHorizontalDragUpdate: (d) => _scrubTo(d.localPosition.dx, width, commit: false),
                  onHorizontalDragEnd: (_) {
                    if (_dragFraction != null) {
                      setState(() => _dragFraction = null);
                    }
                  },
                  onHorizontalDragCancel: () {
                    if (_dragFraction != null) {
                      setState(() => _dragFraction = null);
                    }
                  },
                  child: SizedBox(
                    height: 36,
                    child: Center(
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.centerLeft,
                        children: [
                          Container(
                            height: 4,
                            decoration: BoxDecoration(
                              color: const Color(0x44FFFFFF),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          FractionallySizedBox(
                            widthFactor: fraction,
                            child: Container(
                              height: 4,
                              decoration: BoxDecoration(
                                color: DeskColors.amber,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                          Positioned(
                            left: (width * fraction - 6).clamp(0.0, (width - 12).clamp(0.0, width)),
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: const BoxDecoration(
                                color: DeskColors.paper,
                                shape: BoxShape.circle,
                                boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 4)],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 10),
          Text(
            _format(total),
            style: const TextStyle(
              color: DeskColors.muted,
              fontSize: 11,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}
