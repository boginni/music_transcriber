class DetectedInstrumentEntity {
  final String id;
  final String name;

  /// The share of the recording [DetectedInstrumentEntity] sounds in, 0 to 1.
  ///
  /// QUIRK: it is 0 when the user named the instrument instead.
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
