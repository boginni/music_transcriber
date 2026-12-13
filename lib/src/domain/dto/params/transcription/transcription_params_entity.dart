import '../../entities/picked_file_entity.dart';
import '../../entities/transcription/label_mode_enum.dart';
import '../../entities/transcription/model_size_enum.dart';
import '../../entities/transcription/muscriptor_size_enum.dart';
import '../../entities/transcription/part_request_entity.dart';
import '../../entities/transcription/recording_entity.dart';
import '../../entities/transcription/separation_mode_enum.dart';
import '../../entities/transcription/transcription_engine_enum.dart';

/// Whether instrument hints mean anything for these options: MuScriptor
/// hearing the raw recording looks for them, and instrument separation cuts
/// them out. Demucs stems are fixed.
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

  /// MuScriptor: batch chunks, ~2.5x faster, slightly worse at chunk edges.
  final bool fast;

  /// Instrument ids the song contains (empty = detect them): MuScriptor on
  /// the raw recording is told to look for them, and with
  /// SeparationModeEnum.instruments they are the ones cut out.
  final List<String> hints;

  final ModelSizeEnum isolator;

  /// SeparationModeEnum.instruments: how each instrument's cut is labelled
  /// to MuScriptor (missing: LabelModeEnum.all).
  final Map<String, LabelModeEnum> labels;

  final MuscriptorSizeEnum muscriptor;

  /// SeparationModeEnum.instruments: the user's own parts among `hints`.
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
