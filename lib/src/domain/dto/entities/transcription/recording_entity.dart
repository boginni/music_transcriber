/// A recording opened on the server (decoded, not transcribed yet): the
/// user picks the part of it to transcribe.
class RecordingEntity {
  /// The server's draft id; it becomes the job's id once transcribed.
  final String id;
  final String title;
  final Duration duration;

  /// The waveform: loudest sample per slice, 0..1, evenly over [duration].
  final List<double> peaks;

  /// The whole recording, to preview it.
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

/// A part of a recording.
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
