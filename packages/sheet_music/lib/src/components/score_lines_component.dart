import 'package:flutter/material.dart';

import '../controllers/score_playback_store.dart';
import '../entities/collapse_entity.dart';
import '../entities/score_colors.dart';
import '../layout/score_layout.dart';
import 'score_system_component.dart';

// The sheet as lines down the page.
class ScoreLinesComponent extends StatelessWidget {
  const ScoreLinesComponent({
    super.key,
    required this.layout,
    required this.collapseOf,
    required this.lineKeys,
    required this.colors,
    required this.playback,
    required this.onTapAt,
    this.noteNames,
  });

  final ScoreLayout layout;
  final CollapseEntity? Function(int system) collapseOf;

  // One per line, so a line can be scrolled into view.
  final GlobalKey Function(int system) lineKeys;
  final ScoreColors colors;
  final ScorePlaybackStore playback;
  final List<String>? noteNames;
  final void Function(int system, double dx) onTapAt;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < layout.systems.length; i++)
          ScoreSystemComponent(
            key: lineKeys(i),
            layout: layout,
            index: i,
            collapse: collapseOf(i),
            colors: colors,
            playback: playback,
            noteNames: noteNames,
            onTapAt: (dx) => onTapAt(i, dx),
          ),
      ],
    );
  }
}
