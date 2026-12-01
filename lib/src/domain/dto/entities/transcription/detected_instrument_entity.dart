/// An instrument found in the recording (`SeparationMode.instruments`).
class DetectedInstrumentEntity {
  final String id;
  final String name;

  /// Fraction of the recording it sounds in, 0..1 (0 when it was named by the
  /// user instead of detected).
  final double share;

  /// In a detection the user chooses from: worth isolating by default (the
  /// most present ones).
  final bool suggested;

  const DetectedInstrumentEntity({
    required this.id,
    required this.name,
    required this.share,
    this.suggested = false,
  });

  /// Isolated for playback only: drums aren't written on a staff.
  bool get isDrums => id == 'drums';
}
