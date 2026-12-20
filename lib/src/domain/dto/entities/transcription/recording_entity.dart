class RecordingEntity {
  /// QUIRK: the server's draft id becomes the job's id once transcribed.
  final String id;
  final String title;
  final Duration duration;

  /// The waveform of [RecordingEntity]: loudest sample per slice, 0 to 1.
  ///
  /// The slices spread evenly over [duration].
  final List<double> peaks;

  final String url;

  const RecordingEntity({
    required this.id,
    required this.title,
    required this.duration,
    required this.peaks,
    required this.url,
  });

  ClipEntity get whole => ClipEntity(start: Duration.zero, end: duration);
}

class ClipEntity {
  final Duration start;
  final Duration end;

  const ClipEntity({required this.start, required this.end});

  Duration get length => end - start;

  @override
  bool operator ==(Object other) =>
      other is ClipEntity && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}
