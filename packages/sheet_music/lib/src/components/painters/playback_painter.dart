import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../controllers/score_playback_store.dart';
import '../../entities/score_colors.dart';
import '../../layout/score_layout.dart';
import 'system_painter.dart';

// The cursor and the lit notes of the playback frame, when it is on line
// `index`.
class PlaybackPainter extends CustomPainter {
  PlaybackPainter({
    required this.layout,
    required this.index,
    required this.playback,
    required this.colors,
    List<String>? noteNames,
  }) : _notes = SystemPainter(
         layout,
         layout.systems[index],
         colors: colors,
         noteNames: noteNames,
       ),
       super(repaint: playback);

  final ScoreLayout layout;
  final int index;
  final ScorePlaybackStore playback;
  final ScoreColors colors;
  final SystemPainter _notes;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = playback.frame;
    if (frame.system != index) {
      return;
    }
    final system = layout.systems[index];
    final sp = layout.sp;
    final x = system.cursorX(frame.quarters);
    final top = system.staffTops.first - sp * 1.5;
    final bottom = system.staffTops.last + sp * 5.5;
    // A faint band so the notes on it keep their contrast, and a crisp
    // line at its center for where playback is exactly.
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(x - sp * 0.9, top, x + sp * 0.9, bottom),
          Radius.circular(sp * 0.5),
        ),
        Paint()..color = colors.sounding.withValues(alpha: 0.18),
      )
      ..drawLine(
        Offset(x, top),
        Offset(x, bottom),
        Paint()
          ..color = colors.sounding.withValues(alpha: 0.9)
          ..strokeWidth = math.max(1.5, sp * 0.18),
      );

    for (final mark in frame.marks) {
      final s = mark.staff;
      final el = system.elements[s][mark.element];
      if (mark.glow > 0) {
        final halo = Paint()
          ..color = colors.sounding.withValues(alpha: 0.6 * mark.glow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, sp * 0.7);
        for (final h in el.heads) {
          if (h.note.tiedFromBefore) {
            continue;
          }
          canvas.drawCircle(
            Offset(el.x + h.dx, _notes.staffY(s, h.position)),
            sp * (0.9 + 0.5 * (1 - mark.glow)),
            halo,
          );
        }
      }
      final part = layout.score.staves[s].part;
      _notes
        ..drawNote(
          canvas,
          s,
          el,
          Color.lerp(colors.sounding, colors.ink, mark.fade)!,
        )
        ..drawNoteNames(
          canvas,
          s,
          el,
          color: Color.lerp(colors.sounding, colors.part(part), mark.fade),
          scale: mark.pop,
        );
    }
  }

  @override
  bool shouldRepaint(PlaybackPainter old) =>
      old.index != index ||
      old.layout != layout ||
      old.playback != playback ||
      old.colors != colors;
}
