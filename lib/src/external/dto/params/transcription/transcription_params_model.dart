import '../../../../domain/dto/entities/transcription/transcription_engine.dart';
import '../../../../domain/dto/params/transcription/transcription_params_entity.dart';

class TranscriptionOptionsModel extends TranscriptionOptionsEntity {
  const TranscriptionOptionsModel({
    super.engine,
    super.separate,
    super.simplify,
    super.fast,
    super.hints,
  });

  factory TranscriptionOptionsModel.fromEntity(
    TranscriptionOptionsEntity entity,
  ) {
    return TranscriptionOptionsModel(
      engine: entity.engine,
      separate: entity.separate,
      simplify: entity.simplify,
      fast: entity.fast,
      hints: entity.hints,
    );
  }

  /// Form fields of `POST /transcribe` and `POST /jobs/{id}/transcribe`.
  Map<String, dynamic> toJson() {
    return {
      'engine': engine.name,
      'separate': separate.toString(),
      'simplify': simplify.toString(),
      'fast': fast.toString(),
      // Hints only apply to MuScriptor hearing the raw recording.
      if (engine == TranscriptionEngine.muscriptor && !separate)
        'instruments': hints.join(','),
    };
  }
}

class RescoreParamsModel extends RescoreParamsEntity {
  const RescoreParamsModel({
    required super.jobId,
    required super.partIds,
    required super.simplify,
  });

  factory RescoreParamsModel.fromEntity(RescoreParamsEntity entity) {
    return RescoreParamsModel(
      jobId: entity.jobId,
      partIds: entity.partIds,
      simplify: entity.simplify,
    );
  }

  Map<String, dynamic> toJson() {
    return {'parts': partIds.join(','), 'simplify': simplify.toString()};
  }
}

class SetInstrumentParamsModel extends SetInstrumentParamsEntity {
  const SetInstrumentParamsModel({
    required super.jobId,
    required super.partId,
    required super.program,
  });

  factory SetInstrumentParamsModel.fromEntity(
    SetInstrumentParamsEntity entity,
  ) {
    return SetInstrumentParamsModel(
      jobId: entity.jobId,
      partId: entity.partId,
      program: entity.program,
    );
  }

  Map<String, dynamic> toJson() {
    return {'part': partId, 'program': program};
  }
}
