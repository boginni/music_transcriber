import 'dart:typed_data';

import '../../entities/picked_file_entity.dart';
import '../../entities/transcription/label_mode.dart';
import '../../entities/transcription/model_size.dart';
import '../../entities/transcription/recording_entity.dart';
import '../../entities/transcription/separation_mode.dart';
import '../../entities/transcription/transcription_engine.dart';

/// Whether instrument hints mean anything for these options: MuScriptor
/// hearing the raw recording looks for them, and instrument separation cuts
/// them out. Demucs stems are fixed.
bool optionsUseHints(TranscriptionEngine engine, SeparationMode separation) {
  return switch (separation) {
    SeparationMode.instruments => true,
    SeparationMode.none => engine == TranscriptionEngine.muscriptor,
    SeparationMode.stems => false,
  };
}

/// How to transcribe a recording.
class TranscriptionOptionsEntity {
  final TranscriptionEngine engine;

  /// What the engine hears: the raw recording, Demucs stems, or each
  /// instrument found in it cut out on its own.
  final SeparationMode separation;
  final bool simplify;

  /// MuScriptor: batch chunks, ~2.5x faster, slightly worse at chunk edges.
  final bool fast;

  /// Instrument ids the song contains (empty = detect them): MuScriptor on
  /// the raw recording is told to look for them, and with
  /// [SeparationMode.instruments] they are the ones cut out.
  final List<String> hints;

  /// [SeparationMode.instruments]: which SAM Audio cuts them out.
  final ModelSize isolator;

  /// [SeparationMode.instruments]: how each instrument's cut is labelled
  /// to MuScriptor (missing: [LabelMode.all]).
  final Map<String, LabelMode> labels;

  /// [TranscriptionEngine.muscriptor]: which size.
  final MuscriptorSize muscriptor;

  const TranscriptionOptionsEntity({
    this.engine = TranscriptionEngine.muscriptor,
    this.separation = SeparationMode.instruments,
    this.simplify = true,
    this.fast = false,
    this.hints = const [],
    this.isolator = ModelSize.large,
    this.labels = const {},
    this.muscriptor = MuscriptorSize.large,
  });

  TranscriptionOptionsEntity withHints(
    List<String> hints, {
    Map<String, LabelMode>? labels,
  }) => TranscriptionOptionsEntity(
    engine: engine,
    separation: separation,
    simplify: simplify,
    fast: fast,
    hints: hints,
    isolator: isolator,
    labels: labels ?? this.labels,
    muscriptor: muscriptor,
  );
}

/// Upload a picked recording: a new project.
class CreateProjectParamsEntity {
  final PickedFileEntity file;

  const CreateProjectParamsEntity({required this.file});
}

/// A part of a project's recording as a clip (the existing one if that part
/// is already a clip).
class AddClipParamsEntity {
  final String projectId;
  final ClipEntity clip;

  const AddClipParamsEntity({required this.projectId, required this.clip});
}

/// Find the instruments playing in a clip; saved with the project.
class AnalyzeClipParamsEntity {
  final String projectId;
  final String clipId;

  /// Which PE-A-Frame listens.
  final ModelSize detector;

  const AnalyzeClipParamsEntity({
    required this.projectId,
    required this.clipId,
    this.detector = ModelSize.large,
  });
}

/// Transcribe a clip: a new transcription of the project. With
/// [SeparationMode.instruments], `options.hints` are the instruments chosen:
/// exactly those are isolated.
class TranscribeClipParamsEntity {
  final String projectId;
  final String clipId;
  final TranscriptionOptionsEntity options;

  /// The analysis it follows, if any.
  final String? analysisId;

  const TranscribeClipParamsEntity({
    required this.projectId,
    required this.clipId,
    required this.options,
    this.analysisId,
  });
}

/// Rebuild a job's sheet from its saved notes (no AI).
class RescoreParamsEntity {
  final String jobId;

  /// Parts to put on the sheet, in score order.
  final List<String> partIds;
  final bool simplify;

  const RescoreParamsEntity({
    required this.jobId,
    required this.partIds,
    required this.simplify,
  });
}

/// Remember which instrument a part is played with.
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

/// Turn notes into audio.
class SynthesizeParamsEntity {
  /// Flat: start_s, end_s, midi, start_s, ...
  final Float64List notes;

  /// General MIDI program.
  final int program;

  const SynthesizeParamsEntity({required this.notes, required this.program});
}
