import 'package:flutter/foundation.dart';

// How the staves of moving parts look on one line of the sheet: bands
// (top, bottom) in the line's pixels, how faded and how closed up.
class CollapseEntity {
  const CollapseEntity({
    required this.bands,
    required this.fade,
    required this.shrink,
  });

  final List<(double, double)> bands;

  // 0..1.
  final double fade;
  final double shrink;

  double get gone => shrink * bands.fold(0.0, (sum, b) => sum + b.$2 - b.$1);

  @override
  bool operator ==(Object other) =>
      other is CollapseEntity &&
      other.fade == fade &&
      other.shrink == shrink &&
      listEquals(other.bands, bands);

  @override
  int get hashCode => Object.hash(fade, shrink, bands.length);
}
