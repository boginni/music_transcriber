import 'detected_instrument_entity.dart';
import 'music_style_enum.dart';
import 'recommendation_reason_enum.dart';
import 'separation_mode_enum.dart';

class InstrumentDetectionEntity {
  final String id;

  final String name;

  final String clipId;

  final String title;

  final Duration duration;

  final List<DetectedInstrumentEntity> instruments;
  final TranscriptionEstimateEntity estimate;

  final MusicStyleEnum? style;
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

class RecommendationEntity {
  final SeparationModeEnum separation;

  final List<String> instruments;
  final RecommendationReasonEnum reason;

  const RecommendationEntity({
    required this.separation,
    required this.instruments,
    required this.reason,
  });
}

class TranscriptionEstimateEntity {
  final Duration fixed;

  final Duration isolate;

  final Duration transcribe;
  final Duration transcribeFast;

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

  Duration forMode(
    SeparationModeEnum separation,
    Set<String> chosen, {
    required bool fast,
  }) => switch (separation) {
    SeparationModeEnum.none => fast ? rawFast : raw,
    SeparationModeEnum.stems => fast ? stemsFast : stems,
    SeparationModeEnum.instruments => forChoice(chosen, fast: fast),
  };

  Duration forChoice(Set<String> chosen, {required bool fast}) {
    return fixed +
        isolate * chosen.length +
        (fast ? transcribeFast : transcribe) * chosen.length;
  }
}
