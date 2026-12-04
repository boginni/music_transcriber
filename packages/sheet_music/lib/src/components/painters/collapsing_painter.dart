import 'package:flutter/material.dart';

import '../../entities/collapse_entity.dart';

// Paints `inner` with the collapse's bands faded into the paper, or closed
// up: the music between them moved up by what closed above it.
class CollapsingPainter extends CustomPainter {
  CollapsingPainter(
    this.inner,
    this.collapse,
    this.paper, {
    this.fadeBands = true,
    super.repaint,
  });

  final CustomPainter inner;
  final CollapseEntity? collapse;
  final Color paper;

  final bool fadeBands;

  @override
  void paint(Canvas canvas, Size size) {
    final c = collapse;
    if (c == null) {
      return inner.paint(canvas, size);
    }
    if (c.shrink == 0 && fadeBands) {
      inner.paint(canvas, size);
      final cover = Paint()..color = paper.withValues(alpha: c.fade);
      for (final (top, bottom) in c.bands) {
        canvas.drawRect(Rect.fromLTRB(0, top, size.width, bottom), cover);
      }
      return;
    }
    void piece(double from, double to, double up) {
      canvas
        ..save()
        ..translate(0, -up)
        ..clipRect(Rect.fromLTRB(0, from, size.width, to));
      inner.paint(canvas, size);
      canvas.restore();
    }

    var from = 0.0;
    var up = 0.0;
    for (final (top, bottom) in c.bands) {
      piece(from, top, up);
      up += (bottom - top) * c.shrink;
      from = bottom;
    }
    piece(from, size.height + up, up);
  }

  @override
  bool shouldRepaint(CollapsingPainter old) =>
      old.collapse != collapse ||
      old.paper != paper ||
      inner.shouldRepaint(old.inner);
}
