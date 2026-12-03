import 'detected_instrument_entity.dart';
import 'separation_mode.dart';

/// A part of a recording analyzed before the slow part: which instruments
/// play, what style it is, and how the server recommends transcribing it.
/// The user confirms or changes that.
class InstrumentDetectionEntity {
  /// The analysis' id.
  final String id;

  /// Given by the user; empty: described by what it found.
  final String name;

  /// The project's clip it analyzed.
  final String clipId;

  /// The project's.
  final String title;

  /// Of the clip.
  final Duration duration;

  /// Most present first.
  final List<DetectedInstrumentEntity> instruments;
  final TranscriptionEstimateEntity estimate;

  /// The most present style; null when none is clear.
  final MusicStyle? style;
  final RecommendationEntity? recommended;

  const InstrumentDetectionEntity({
    required this.id,
    this.name = '',
    this.clipId = '',
    required this.title,
    required this.duration,
    required this.instruments,
    required this.estimate,
    this.style,
    this.recommended,
  });

  /// Chosen by hand: no detector listened (no shares, style or estimate).
  bool get manual => id.isEmpty;

  Set<String> get suggested => {
    for (final i in instruments)
      if (i.suggested) i.id,
  };
}

enum MusicStyle { electronic, rockPop, jazz, orchestral, soloPiano }

/// Why a way of transcribing is recommended.
enum RecommendationReason {
  /// Synths blur when isolated: the raw mix, instruments named.
  electronic,

  /// One instrument: isolating only loses detail.
  solo,

  /// Several acoustic instruments: each isolated.
  ensemble,
}

class RecommendationEntity {
  final SeparationMode separation;

  /// Named to the engine (raw recording) or isolated.
  final List<String> instruments;
  final RecommendationReason reason;

  const RecommendationEntity({
    required this.separation,
    required this.instruments,
    required this.reason,
  });
}

/// How long transcribing takes on the server's GPU, in parts.
class TranscriptionEstimateEntity {
  /// Loading the models, finding the beats.
  final Duration fixed;

  /// Per isolated instrument (drums too).
  final Duration isolate;

  /// Per transcribed instrument.
  final Duration transcribe;
  final Duration transcribeFast;

  /// Whole runs in the other modes.
  final Duration raw;
  final Duration rawFast;
  final Duration stems;
  final Duration stemsFast;

  const TranscriptionEstimateEntity({
    required this.fixed,
    required this.isolate,
    required this.transcribe,
    required this.transcribeFast,
    this.raw = Duration.zero,
    this.rawFast = Duration.zero,
    this.stems = Duration.zero,
    this.stemsFast = Duration.zero,
  });

  /// For [separation] with [chosen] instrument ids.
  Duration forMode(
    SeparationMode separation,
    Set<String> chosen, {
    required bool fast,
  }) => switch (separation) {
    SeparationMode.none => fast ? rawFast : raw,
    SeparationMode.stems => fast ? stemsFast : stems,
    SeparationMode.instruments => forChoice(chosen, fast: fast),
  };

  /// For [chosen] instrument ids. A single pitched instrument is
  /// transcribed once; drums are isolated, not transcribed.
  Duration forChoice(Set<String> chosen, {required bool fast}) {
    final pitched = chosen.where((id) => id != 'drums').length;
    return fixed +
        isolate * chosen.length +
        (fast ? transcribeFast : transcribe) * pitched;
  }
}
