import 'package:flutter/material.dart';

import 'system_painter.dart';

class LabelsPainter extends CustomPainter {
  LabelsPainter(this.system, this.background);

  final SystemPainter system;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    system.paintLabels(canvas);
  }

  @override
  bool shouldRepaint(LabelsPainter old) =>
      system.shouldRepaint(old.system) || old.background != background;
}
