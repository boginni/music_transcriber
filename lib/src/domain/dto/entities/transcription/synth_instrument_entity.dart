/// An instrument the app's synthesizer can play a part with.
class SynthInstrumentEntity {
  /// General MIDI program.
  final int program;
  final String name;

  const SynthInstrumentEntity({required this.program, required this.name});
}
