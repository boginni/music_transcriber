import 'detected_instrument_entity.dart';

/// Which instruments a recording has, before the slow part: the user
/// chooses which of them to isolate and transcribe. Saved on the server as a
/// draft until then.
class InstrumentDetectionEntity {
  /// The draft's id (it becomes the job's id once transcribed).
  final String id;
  final String title;

  /// Of the recording.
  final Duration duration;

  /// Most present first.
  final List<DetectedInstrumentEntity> instruments;
  final TranscriptionEstimateEntity estimate;

  const InstrumentDetectionEntity({
    required this.id,
    required this.title,
    required this.duration,
    required this.instruments,
    required this.estimate,
  });

  Set<String> get suggested => {
    for (final i in instruments)
      if (i.suggested) i.id,
  };
}

/// How long isolating and transcribing takes on the server's GPU, in parts.
class TranscriptionEstimateEntity {
  /// Loading the models, finding the beats.
  final Duration fixed;

  /// Per isolated instrument (drums too).
  final Duration isolate;

  /// Per transcribed instrument.
  final Duration transcribe;
  final Duration transcribeFast;

  const TranscriptionEstimateEntity({
    required this.fixed,
    required this.isolate,
    required this.transcribe,
    required this.transcribeFast,
  });

  /// For [chosen] instrument ids. A single pitched instrument is
  /// transcribed once; drums are isolated, not transcribed.
  Duration forChoice(Set<String> chosen, {required bool fast}) {
    final pitched = chosen.where((id) => id != 'drums').length;
    return fixed +
        isolate * chosen.length +
        (fast ? transcribeFast : transcribe) * pitched;
  }
}
