/// Transcription engines the server offers (see server/pipeline/engines.py).
enum TranscriptionEngine {
  /// MuScriptor (2026): any instruments, labels every note with one.
  muscriptor,

  /// ByteDance piano model (2020): everything it hears becomes piano.
  piano,
}
