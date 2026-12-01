/// The beat grid a sheet is written on.
///
/// A recording time `t` (seconds) sits at score position
/// `(t + lead) * bpm / 60` quarter notes: [lead] shifts the music so bar lines
/// fall on the detected downbeats.
class TimingEntity {
  final double bpm;
  final int beatsPerBar;
  final double lead;

  /// False when the tempo drifts (the sheet uses the dominant one).
  final bool steady;

  const TimingEntity({
    required this.bpm,
    required this.beatsPerBar,
    required this.lead,
    required this.steady,
  });

  double get barSeconds => beatsPerBar * 60 / bpm;

  /// Recording time of a score position (quarter notes).
  double secondsAt(double quarters) => quarters * 60 / bpm - lead;

  /// Score position (quarter notes) of a recording time.
  double quartersAt(double seconds) => (seconds + lead) * bpm / 60;

  /// 1-based bar playing at [seconds].
  int barAt(double seconds) => ((seconds + lead) / barSeconds).floor() + 1;
}
