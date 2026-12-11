import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../timeline/time_resolution.dart';

/// Horizontal time-slice selector pill bar at the top of `BatchPreview`.
class PreviewSliceBar extends StatelessWidget {
  final List<PreviewSlice> slices;
  final String activeId;
  final ScrollController controller;
  final bool ignoring;
  final ValueChanged<PreviewSlice> onSelect;

  const PreviewSliceBar({
    super.key,
    required this.slices,
    required this.activeId,
    required this.controller,
    required this.ignoring,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return IgnorePointer(
      ignoring: ignoring,
      child: ListView.separated(
        controller: controller,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.only(left: 12 + safe.left, right: 12 + safe.right),
        itemCount: slices.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final slice = slices[index];
          final selected = slice.id == activeId;
          return GestureDetector(
            onTap: () => onSelect(slice),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: selected ? DeskColors.amber : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: selected ? DeskColors.amber : DeskColors.line),
              ),
              child: Text(
                '${slice.label}  ${slice.items.length}',
                style: TextStyle(
                  color: selected ? DeskColors.ink : DeskColors.paper,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
