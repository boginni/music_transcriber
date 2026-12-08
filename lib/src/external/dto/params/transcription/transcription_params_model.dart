import 'dart:convert';

import '../../../../domain/dto/entities/transcription/label_mode_enum.dart';
import '../../../../domain/dto/entities/transcription/transcription_engine_enum.dart';
import '../../../../domain/dto/entities/transcription/separation_mode_enum.dart';
import '../../../../domain/dto/params/transcription/transcription_params_entity.dart';

class TranscriptionOptionsModel extends TranscriptionOptionsEntity {
  const TranscriptionOptionsModel({
    super.engine,
    super.separation,
    super.simplify,
    super.fast,
    super.hints,
    super.isolator,
    super.labels,
    super.muscriptor,
    super.parts,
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
      isolator: entity.isolator,
      labels: entity.labels,
      muscriptor: entity.muscriptor,
      parts: entity.parts,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'engine': engine.name,
      'separation': separation.name,
      'simplify': simplify.toString(),
      'fast': fast.toString(),
      if (engine == TranscriptionEngineEnum.muscriptor)
        'muscriptor': muscriptor.name,
      if (optionsUseHints(engine, separation)) 'instruments': hints.join(','),
      if (separation == SeparationModeEnum.instruments) ...{
        'isolator': isolator.name,
        'labels': [
          for (final MapEntry(:key, :value) in labels.entries)
            if (value != LabelModeEnum.all) '$key:${value.name}',
        ].join(','),
        if (parts.isNotEmpty)
          'parts': jsonEncode([
            for (final p in parts)
              {
                'id': p.id,
                'name': p.name,
                'prompt': p.prompt,
                'label': p.label,
              },
          ]),
      },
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
