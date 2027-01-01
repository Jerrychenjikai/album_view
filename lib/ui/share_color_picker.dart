import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../theme/app_theme.dart';

/// Secondary menu panel for picking a custom share template border color:
/// includes a circular HSV color wheel, a brightness slider, and 5 theme
/// color swatches extracted from the background photo.
class ShareBorderColorPicker extends StatefulWidget {
  final Color color;
  final List<Color> themeColors;
  final ValueChanged<Color> onColorChanged;
  final ValueChanged<Color> onColorChangeEnd;

  const ShareBorderColorPicker({
    super.key,
    required this.color,
    required this.themeColors,
    required this.onColorChanged,
    required this.onColorChangeEnd,
  });

  @override
  State<ShareBorderColorPicker> createState() => _ShareBorderColorPickerState();
}

class _ShareBorderColorPickerState extends State<ShareBorderColorPicker> {
  static const double _wheelSize = 148.0;
  late HSVColor _hsv;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.color);
  }

  @override
  void didUpdateWidget(ShareBorderColorPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.color.toARGB32() != widget.color.toARGB32()) {
      final incoming = HSVColor.fromColor(widget.color);
      // Preserve hue when saturation is near zero so dragging brightness feels stable.
      _hsv = incoming.saturation < 0.01 ? incoming.withHue(_hsv.hue) : incoming;
    }
  }

  void _updateFromWheel(Offset localPos, {required bool commit}) {
    const r = _wheelSize / 2;
    final dx = localPos.dx - r;
    final dy = localPos.dy - r;
    final dist = math.sqrt(dx * dx + dy * dy);
    final sat = (dist / r).clamp(0.0, 1.0);
    final angle = math.atan2(dy, dx);
    final hue = ((angle * 180 / math.pi) + 360) % 360;
    final next = HSVColor.fromAHSV(1.0, hue, sat, _hsv.value.clamp(0.1, 1.0));
    setState(() => _hsv = next);
    final color = next.toColor();
    widget.onColorChanged(color);
    if (commit) widget.onColorChangeEnd(color);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final currentColor = _hsv.toColor();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: SizedBox(
        width: 196,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            GestureDetector(
              key: const ValueKey('share-color-wheel'),
              onPanDown: (d) => _updateFromWheel(d.localPosition, commit: false),
              onPanUpdate: (d) => _updateFromWheel(d.localPosition, commit: false),
              onPanEnd: (_) => widget.onColorChangeEnd(_hsv.toColor()),
              onTapUp: (d) => _updateFromWheel(d.localPosition, commit: true),
              child: SizedBox(
                width: _wheelSize,
                height: _wheelSize,
                child: CustomPaint(
                  painter: _ColorWheelPainter(hsv: _hsv),
                ),
              ),
            ),
            const SizedBox(height: 6),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: DeskColors.amber,
                inactiveTrackColor: DeskColors.line,
                thumbColor: currentColor,
                overlayColor: DeskColors.amber.withValues(alpha: 0.18),
                trackHeight: 3.0,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
              ),
              child: Slider(
                key: const ValueKey('share-color-brightness-slider'),
                value: _hsv.value.clamp(0.08, 1.0),
                min: 0.08,
                max: 1.0,
                onChanged: (v) {
                  final next = _hsv.withValue(v);
                  setState(() => _hsv = next);
                  widget.onColorChanged(next.toColor());
                },
                onChangeEnd: (v) {
                  final next = _hsv.withValue(v);
                  setState(() => _hsv = next);
                  widget.onColorChangeEnd(next.toColor());
                },
              ),
            ),
            if (widget.themeColors.isNotEmpty) ...[
              const SizedBox(height: 2),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.shareThemeColors,
                  style: const TextStyle(
                    color: DeskColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < widget.themeColors.length; i++)
                    _ThemeColorSwatch(
                      key: ValueKey('share-theme-color-$i'),
                      color: widget.themeColors[i],
                      selected: widget.themeColors[i].toARGB32() == widget.color.toARGB32(),
                      onTap: () {
                        final picked = widget.themeColors[i];
                        setState(() => _hsv = HSVColor.fromColor(picked));
                        widget.onColorChanged(picked);
                        widget.onColorChangeEnd(picked);
                      },
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ThemeColorSwatch extends StatelessWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeColorSwatch({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? DeskColors.amber : DeskColors.line,
            width: selected ? 2.0 : 1.0,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

class _ColorWheelPainter extends CustomPainter {
  final HSVColor hsv;

  const _ColorWheelPainter({required this.hsv});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // 1. Hue sweep gradient at current brightness.
    final v = hsv.value.clamp(0.08, 1.0);
    final hueColors = [
      for (var deg = 0; deg <= 360; deg += 30)
        HSVColor.fromAHSV(1.0, (deg % 360).toDouble(), 1.0, v).toColor(),
    ];
    canvas.drawCircle(
      center,
      radius,
      Paint()..shader = SweepGradient(colors: hueColors).createShader(rect),
    );

    // 2. Radial saturation fade (center = desaturated white*v, edge = full saturation).
    final centerWhite = HSVColor.fromAHSV(1.0, 0.0, 0.0, v).toColor();
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [centerWhite, centerWhite.withValues(alpha: 0.0)],
        ).createShader(rect),
    );

    // 3. Subtle outer rim.
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = DeskColors.line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // 4. Current color indicator thumb.
    final rad = hsv.hue * math.pi / 180.0;
    final thumbOffset = center + Offset(math.cos(rad) * hsv.saturation * radius, math.sin(rad) * hsv.saturation * radius);
    canvas.drawCircle(
      thumbOffset,
      7.0,
      Paint()
        ..color = const Color(0x66000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawCircle(thumbOffset, 6.5, Paint()..color = hsv.toColor());
    canvas.drawCircle(
      thumbOffset,
      6.5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(_ColorWheelPainter oldDelegate) => oldDelegate.hsv != hsv;
}
