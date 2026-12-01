/// What the transcription engine hears (see server/server.py).
enum SeparationMode {
  /// The raw recording.
  none,

  /// Demucs' six fixed stems (vocals, guitar, piano, bass, other, drums),
  /// each transcribed on its own.
  stems,

  /// The instruments found in the recording (PE-A-Frame), each cut out of it
  /// (SAM Audio) and transcribed told which instrument it is.
  instruments;

  /// Parses the server's value; jobs saved before it existed only say whether
  /// they were separated.
  static SeparationMode fromJson(Object? value, {required bool separated}) {
    final named = SeparationMode.values.asNameMap()[value];
    return named ?? (separated ? stems : none);
  }
}
