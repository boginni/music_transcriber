import '../../../../domain/dto/params/transcription/transcription_params_entity.dart';

class TranscriptionOptionsModel extends TranscriptionOptionsEntity {
  const TranscriptionOptionsModel({
    super.engine,
    super.separation,
    super.simplify,
    super.fast,
    super.hints,
  });

  factory TranscriptionOptionsModel.fromEntity(
    TranscriptionOptionsEntity entity,
  ) {
    return TranscriptionOptionsModel(
      engine: entity.engine,
      separation: entity.separation,
      simplify: entity.simplify,
      fast: entity.fast,
      hints: entity.hints,
    );
  }

  /// Form fields of `POST /transcribe` and `POST /jobs/{id}/transcribe`.
  Map<String, dynamic> toJson() {
    return {
      'engine': engine.name,
      'separation': separation.name,
      'simplify': simplify.toString(),
      'fast': fast.toString(),
      if (optionsUseHints(engine, separation)) 'instruments': hints.join(','),
    };
  }
}

class TranscribeDetectionParamsModel extends TranscribeDetectionParamsEntity {
  const TranscribeDetectionParamsModel({
    required super.detectionId,
    required super.instruments,
    required super.options,
  });

  factory TranscribeDetectionParamsModel.fromEntity(
    TranscribeDetectionParamsEntity entity,
  ) {
    return TranscribeDetectionParamsModel(
      detectionId: entity.detectionId,
      instruments: entity.instruments,
      options: entity.options,
    );
  }

  /// Form fields of `POST /drafts/{id}/transcribe`.
  Map<String, dynamic> toJson() {
    return {
      'instruments': instruments.join(','),
      'engine': options.engine.name,
      'fast': options.fast.toString(),
      'simplify': options.simplify.toString(),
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
