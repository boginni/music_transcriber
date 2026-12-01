import '../../../../domain/dto/entities/transcription/detected_instrument_entity.dart';
import '../../../../domain/dto/entities/transcription/instrument_detection_entity.dart';

/// `POST /detect` and `POST /jobs/{id}/detect`.
class InstrumentDetectionModel extends InstrumentDetectionEntity {
  const InstrumentDetectionModel({
    required super.id,
    required super.title,
    required super.duration,
    required super.instruments,
    required super.estimate,
  });

  factory InstrumentDetectionModel.fromJson(Map<String, dynamic> json) {
    final estimate = json['estimate'] as Map<String, dynamic>;
    Duration seconds(dynamic value) =>
        Duration(milliseconds: ((value as num) * 1000).round());
    return InstrumentDetectionModel(
      id: json['id'] as String,
      title: json['title'] as String,
      duration: seconds(json['duration']),
      instruments: [
        for (final i
            in (json['instruments'] as List).cast<Map<String, dynamic>>())
          DetectedInstrumentEntity(
            id: i['id'] as String,
            name: i['name'] as String,
            share: (i['share'] as num).toDouble(),
            suggested: i['suggested'] as bool? ?? false,
          ),
      ],
      estimate: TranscriptionEstimateEntity(
        fixed: seconds(estimate['fixed']),
        isolate: seconds(estimate['isolate']),
        transcribe: seconds(estimate['transcribe']),
        transcribeFast: seconds(estimate['transcribe_fast']),
      ),
    );
  }
}
