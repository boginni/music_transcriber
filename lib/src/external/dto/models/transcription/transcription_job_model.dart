import '../../../../domain/dto/entities/transcription/separation_mode.dart';
import '../../../../domain/dto/entities/transcription/transcription_engine.dart';
import '../../../../domain/dto/entities/transcription/transcription_job_entity.dart';

import 'recording_model.dart';

class TranscriptionJobModel extends TranscriptionJobEntity {
  const TranscriptionJobModel({
    required super.id,
    required super.title,
    required super.created,
    required super.duration,
    super.clip,
    required super.engine,
    required super.separation,
    required super.fast,
    required super.hints,
    required super.parts,
  });

  factory TranscriptionJobModel.fromJson(Map<String, dynamic> json) {
    final duration = json['duration'] as num?;
    return TranscriptionJobModel(
      id: json['id'] as String,
      title: json['title'] as String,
      created: DateTime.fromMillisecondsSinceEpoch(
        ((json['created'] as num) * 1000).round(),
      ),
      duration: duration == null
          ? null
          : Duration(milliseconds: (duration * 1000).round()),
      engine: TranscriptionEngine.values.byName(json['engine'] as String),
      separation: SeparationMode.fromJson(
        json['separation'],
        separated: json['separated'] as bool,
      ),
      fast: json['fast'] as bool? ?? false,
      hints: (json['hints'] as List?)?.cast<String>() ?? const [],
      parts: (json['parts'] as List).cast<String>(),
      clip: ClipModel.fromJson(json['clip']),
    );
  }
}
