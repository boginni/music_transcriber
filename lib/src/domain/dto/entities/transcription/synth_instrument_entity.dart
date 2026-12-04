class SynthInstrumentEntity {
  final int program;
  final String name;

  // A drum kit, for drum parts.
  final bool percussion;

  const SynthInstrumentEntity({
    required this.program,
    required this.name,
    this.percussion = false,
  });
}
