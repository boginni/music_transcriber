class DetectedInstrumentEntity {
  final String id;
  final String name;

  /// Fraction of the recording it sounds in, 0..1 (0 when it was named by the
  /// user instead of detected).
  final double share;

  final bool suggested;

  const DetectedInstrumentEntity({
    required this.id,
    required this.name,
    required this.share,
    this.suggested = false,
  });

  bool get isDrums => id == 'drums';
}
