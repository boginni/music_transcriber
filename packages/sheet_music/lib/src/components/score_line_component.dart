import 'package:flutter/material.dart';

import '../controllers/score_playback_store.dart';
import '../entities/collapse_entity.dart';
import '../entities/score_colors.dart';
import '../layout/score_layout.dart';
import 'painters/collapsing_painter.dart';
import 'painters/labels_painter.dart';
import 'painters/system_painter.dart';
import 'score_system_component.dart';

// The sheet as one long line, scrolled sideways, the parts' names kept in
// view.
class ScoreLineComponent extends StatelessWidget {
  const ScoreLineComponent({
    super.key,
    required this.layout,
    required this.collapse,
    required this.scroll,
    required this.colors,
    required this.playback,
    required this.onTapAt,
    this.noteNames,
  });

  final ScoreLayout layout;
  final CollapseEntity? collapse;
  final ScrollController scroll;
  final ScoreColors colors;
  final ScorePlaybackStore playback;
  final List<String>? noteNames;
  final ValueChanged<double> onTapAt;

  @override
  Widget build(BuildContext context) {
    final system = layout.systems.single;
    return SizedBox(
      height: system.height - (collapse?.gone ?? 0),
      child: Stack(
        children: [
          Scrollbar(
            controller: scroll,
            child: SingleChildScrollView(
              controller: scroll,
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: layout.width,
                child: ScoreSystemComponent(
                  layout: layout,
                  index: 0,
                  collapse: collapse,
                  colors: colors,
                  playback: playback,
                  noteNames: noteNames,
                  onTapAt: onTapAt,
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: system.headerX,
            child: IgnorePointer(
              child: CustomPaint(
                painter: CollapsingPainter(
                  LabelsPainter(
                    SystemPainter(layout, system, colors: colors),
                    colors.paper,
                  ),
                  collapse,
                  colors.paper,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
