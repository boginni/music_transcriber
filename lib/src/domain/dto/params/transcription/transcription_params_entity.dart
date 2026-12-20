import '../../entities/picked_file_entity.dart';
import '../../entities/transcription/label_mode_enum.dart';
import '../../entities/transcription/model_size_enum.dart';
import '../../entities/transcription/muscriptor_size_enum.dart';
import '../../entities/transcription/part_request_entity.dart';
import '../../entities/transcription/recording_entity.dart';
import '../../entities/transcription/separation_mode_enum.dart';
import '../../entities/transcription/transcription_engine_enum.dart';

/// Returns whether instrument hints mean anything for [engine] and [separation].
///
/// MuScriptor hearing the raw recording looks for them, and
/// [SeparationModeEnum.instruments] cuts them out; Demucs stems are fixed.
bool optionsUseHints(
  TranscriptionEngineEnum engine,
  SeparationModeEnum separation,
) {
  return switch (separation) {
    SeparationModeEnum.instruments => true,
    SeparationModeEnum.none => engine == TranscriptionEngineEnum.muscriptor,
    SeparationModeEnum.stems => false,
  };
}

class TranscriptionOptionsEntity {
  final TranscriptionEngineEnum engine;

  final SeparationModeEnum separation;
  final bool simplify;

  /// MEASURED: batching MuScriptor's chunks is about 2.5x faster, slightly worse at edges.
  final bool fast;

  /// The song's instrument ids, empty to detect them; see [optionsUseHints].
  ///
  /// MuScriptor on the raw recording is told to look for them, and with
  /// [SeparationModeEnum.instruments] they are the ones cut out.
  final List<String> hints;

  final ModelSizeEnum isolator;

  /// The label each cut gets for [SeparationModeEnum.instruments], [LabelModeEnum.all] if missing.
  final Map<String, LabelModeEnum> labels;

  final MuscriptorSizeEnum muscriptor;

  /// The user's own parts among [hints], for [SeparationModeEnum.instruments].
  final List<PartRequestEntity> parts;

  const TranscriptionOptionsEntity({
    this.engine = TranscriptionEngineEnum.muscriptor,
    this.separation = SeparationModeEnum.instruments,
    this.simplify = true,
    this.fast = false,
    this.hints = const [],
    this.isolator = ModelSizeEnum.large,
    this.labels = const {},
    this.muscriptor = MuscriptorSizeEnum.large,
    this.parts = const [],
  });

  TranscriptionOptionsEntity withHints(
    List<String> hints, {
    Map<String, LabelModeEnum>? labels,
    List<PartRequestEntity>? parts,
  }) => TranscriptionOptionsEntity(
    engine: engine,
    separation: separation,
    simplify: simplify,
    fast: fast,
    hints: hints,
    isolator: isolator,
    labels: labels ?? this.labels,
    muscriptor: muscriptor,
    parts: parts ?? this.parts,
  );
}

class CreateProjectParamsEntity {
  final PickedFileEntity file;

  const CreateProjectParamsEntity({required this.file});
}

class AddClipParamsEntity {
  final String projectId;
  final ClipEntity clip;

  const AddClipParamsEntity({required this.projectId, required this.clip});
}

class AnalyzeClipParamsEntity {
  final String projectId;
  final String clipId;

  final ModelSizeEnum detector;

  const AnalyzeClipParamsEntity({
    required this.projectId,
    required this.clipId,
    this.detector = ModelSizeEnum.large,
  });
}

class TranscribeClipParamsEntity {
  final String projectId;
  final String clipId;
  final TranscriptionOptionsEntity options;

  final String? analysisId;

  const TranscribeClipParamsEntity({
    required this.projectId,
    required this.clipId,
    required this.options,
    this.analysisId,
  });
}

class RescoreParamsEntity {
  final String jobId;

  final List<String> partIds;
  final bool simplify;

  const RescoreParamsEntity({
    required this.jobId,
    required this.partIds,
    required this.simplify,
  });
}

class SetInstrumentParamsEntity {
  final String jobId;
  final String partId;
  final int program;

  const SetInstrumentParamsEntity({
    required this.jobId,
    required this.partId,
    required this.program,
  });
}
