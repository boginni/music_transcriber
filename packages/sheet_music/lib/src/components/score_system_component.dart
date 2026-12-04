import 'package:flutter/material.dart';

import '../controllers/score_playback_store.dart';
import '../entities/collapse_entity.dart';
import '../entities/score_colors.dart';
import '../layout/score_layout.dart';
import 'painters/collapsing_painter.dart';
import 'painters/playback_painter.dart';
import 'painters/system_painter.dart';

// One line of the sheet: the engraving, and playback drawn over it.
class ScoreSystemComponent extends StatelessWidget {
  const ScoreSystemComponent({
    super.key,
    required this.layout,
    required this.index,
    required this.collapse,
    required this.colors,
    required this.playback,
    required this.onTapAt,
    this.noteNames,
  });

  final ScoreLayout layout;
  final int index;
  final CollapseEntity? collapse;
  final ScoreColors colors;
  final ScorePlaybackStore playback;
  final List<String>? noteNames;

  // Pixels across the line.
  final ValueChanged<double> onTapAt;

  @override
  Widget build(BuildContext context) {
    final system = layout.systems[index];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => onTapAt(d.localPosition.dx),
      child: SizedBox(
        height: system.height - (collapse?.gone ?? 0),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // The engraving never changes while playing: cache it.
            RepaintBoundary(
              child: CustomPaint(
                painter: CollapsingPainter(
                  SystemPainter(
                    layout,
                    system,
                    colors: colors,
                    noteNames: noteNames,
                  ),
                  collapse,
                  colors.paper,
                ),
              ),
            ),
            CustomPaint(
              painter: CollapsingPainter(
                PlaybackPainter(
                  layout: layout,
                  index: index,
                  playback: playback,
                  colors: colors,
                  noteNames: noteNames,
                ),
                collapse,
                colors.paper,
                // Nothing plays on a staff on its way out or in.
                fadeBands: false,
                repaint: playback,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
