// The beat grid a sheet is written on.
//
// A recording time `t` (seconds) sits at score position
// `(t + lead) * bpm / 60` quarter notes: lead shifts the music so bar lines
// fall on the detected downbeats.
class TimingEntity {
  final double bpm;
  final int beatsPerBar;
  final double lead;

  final bool steady;

  const TimingEntity({
    required this.bpm,
    required this.beatsPerBar,
    required this.lead,
    required this.steady,
  });

  double get barSeconds => beatsPerBar * 60 / bpm;

  double secondsAt(double quarters) => quarters * 60 / bpm - lead;

  double quartersAt(double seconds) => (seconds + lead) * bpm / 60;

  // 1-based bar playing at seconds.
  int barAt(double seconds) => ((seconds + lead) / barSeconds).floor() + 1;

  // Where bar `bar` (1-based) starts.
  double barStart(int bar) => secondsAt((bar - 1) * beatsPerBar.toDouble());

  // The start of the bar `by` bars from the one playing at `seconds`. Just
  // past a bar line counts as on it, so pressing back twice goes two bars.
  double barStartFrom(double seconds, int by) =>
      barStart(barAt(seconds + _onTheLine) + by);

  static const _onTheLine = 0.05;
}
