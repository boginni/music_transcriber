import '../../../../domain/dto/entities/transcription/detected_instrument_entity.dart';
import '../../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../../../domain/dto/entities/transcription/music_style_enum.dart';
import '../../../../domain/dto/entities/transcription/recommendation_reason_enum.dart';
import '../../../../domain/dto/entities/transcription/separation_mode_enum.dart';

const musicStyles = {
  'electronic': MusicStyleEnum.electronic,
  'rock_pop': MusicStyleEnum.rockPop,
  'jazz': MusicStyleEnum.jazz,
  'orchestral': MusicStyleEnum.orchestral,
  'solo_piano': MusicStyleEnum.soloPiano,
};

class InstrumentDetectionModel extends InstrumentDetectionEntity {
  const InstrumentDetectionModel({
    required super.id,
    super.name,
    super.clipId,
    required super.title,
    required super.duration,
    required super.instruments,
    required super.estimate,
    super.style,
    super.recommended,
  });

  factory InstrumentDetectionModel.fromJson(Map<String, dynamic> json) {
    final estimate = json['estimate'] as Map<String, dynamic>;

    Duration seconds(dynamic seconds) =>
        Duration(milliseconds: ((seconds as num) * 1000).round());

    return InstrumentDetectionModel(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      clipId: json['clip'] as String? ?? '',
      title: json['title'] as String,
      duration: seconds(json['duration']),
      instruments: [
        for (final instrument
            in (json['instruments'] as List).cast<Map<String, dynamic>>())
          DetectedInstrumentEntity(
            id: instrument['id'] as String,
            name: instrument['name'] as String,
            share: (instrument['share'] as num).toDouble(),
            suggested: instrument['suggested'] as bool? ?? false,
          ),
      ],
      estimate: TranscriptionEstimateEntity(
        fixed: seconds(estimate['fixed']),
        isolate: seconds(estimate['isolate']),
        transcribe: seconds(estimate['transcribe']),
        transcribeFast: seconds(estimate['transcribe_fast']),
        raw: seconds(estimate['raw'] ?? 0),
        rawFast: seconds(estimate['raw_fast'] ?? 0),
        stems: seconds(estimate['stems'] ?? 0),
        stemsFast: seconds(estimate['stems_fast'] ?? 0),
      ),
      style: musicStyles[json['style']],
      recommended: _recommendationFromJson(json['recommended']),
    );
  }

  static RecommendationEntity? _recommendationFromJson(Object? json) {
    if (json case {
      'separation': final String separation,
      'instruments': final List<dynamic> instruments,
      'reason': final String reasonName,
    }) {
      final reason = RecommendationReasonEnum.values.asNameMap()[reasonName];

      if (reason == null) return null;

      return RecommendationEntity(
        separation: SeparationModeEnum.fromJson(
          separation,
          wasSeparated: false,
        ),
        instruments: instruments.cast<String>(),
        reason: reason,
      );
    }

    return null;
  }
}
