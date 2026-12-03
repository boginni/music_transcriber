import 'dart:math' as math;

import 'package:flutter/material.dart';

// start, end and position are fractions of the recording (0..1).
class WaveformPainter extends CustomPainter {
  WaveformPainter({
    required this.peaks,
    required this.start,
    required this.end,
    required this.position,
    required this.selected,
    required this.unselected,
    required this.highlight,
    required this.playhead,
  });

  final List<double> peaks;
  final double start;
  final double end;
  final double position;
  final Color selected;
  final Color unselected;
  final Color highlight;
  final Color playhead;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTRB(start * size.width, 0, end * size.width, size.height),
      Paint()..color = highlight,
    );
    if (peaks.isNotEmpty) {
      final mid = size.height / 2;
      final step = size.width / peaks.length;
      final on = Paint()
        ..color = selected
        ..strokeWidth = math.max(1, step * 0.7);
      final off = Paint()
        ..color = unselected
        ..strokeWidth = on.strokeWidth;
      for (final (i, p) in peaks.indexed) {
        final x = (i + 0.5) * step;
        final f = x / size.width;
        final h = math.max(1, p * mid * 0.95);
        canvas.drawLine(
          Offset(x, mid - h),
          Offset(x, mid + h),
          f >= start && f <= end ? on : off,
        );
      }
    }
    final x = position.clamp(0.0, 1.0) * size.width;
    canvas.drawLine(
      Offset(x, 0),
      Offset(x, size.height),
      Paint()
        ..color = playhead
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(WaveformPainter old) =>
      old.peaks != peaks ||
      old.start != start ||
      old.end != end ||
      old.position != position ||
      old.selected != selected;
}
