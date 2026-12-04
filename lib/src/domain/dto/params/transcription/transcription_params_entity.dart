import 'dart:typed_data';

import '../../entities/picked_file_entity.dart';
import '../../entities/transcription/label_mode.dart';
import '../../entities/transcription/part_request_entity.dart';
import '../../entities/transcription/model_size.dart';
import '../../entities/transcription/recording_entity.dart';
import '../../entities/transcription/separation_mode.dart';
import '../../entities/transcription/synth_sound.dart';
import '../../entities/transcription/transcription_engine.dart';

// Whether instrument hints mean anything for these options: MuScriptor
// hearing the raw recording looks for them, and instrument separation cuts
// them out. Demucs stems are fixed.
bool optionsUseHints(TranscriptionEngine engine, SeparationMode separation) {
  return switch (separation) {
    SeparationMode.instruments => true,
    SeparationMode.none => engine == TranscriptionEngine.muscriptor,
    SeparationMode.stems => false,
  };
}

class TranscriptionOptionsEntity {
  final TranscriptionEngine engine;

  final SeparationMode separation;
  final bool simplify;

  // MuScriptor: batch chunks, ~2.5x faster, slightly worse at chunk edges.
  final bool fast;

  // Instrument ids the song contains (empty = detect them): MuScriptor on
  // the raw recording is told to look for them, and with
  // SeparationMode.instruments they are the ones cut out.
  final List<String> hints;

  final ModelSize isolator;

  // SeparationMode.instruments: how each instrument's cut is labelled
  // to MuScriptor (missing: LabelMode.all).
  final Map<String, LabelMode> labels;

  final MuscriptorSize muscriptor;

  // SeparationMode.instruments: the user's own parts among `hints`.
  final List<PartRequestEntity> parts;

  const TranscriptionOptionsEntity({
    this.engine = TranscriptionEngine.muscriptor,
    this.separation = SeparationMode.instruments,
    this.simplify = true,
    this.fast = false,
    this.hints = const [],
    this.isolator = ModelSize.large,
    this.labels = const {},
    this.muscriptor = MuscriptorSize.large,
    this.parts = const [],
  });

  TranscriptionOptionsEntity withHints(
    List<String> hints, {
    Map<String, LabelMode>? labels,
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

  final ModelSize detector;

  const AnalyzeClipParamsEntity({
    required this.projectId,
    required this.clipId,
    this.detector = ModelSize.large,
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

class SynthesizeParamsEntity {
  // Flat: start_s, end_s, midi, start_s, ...
  final Float64List notes;

  final int program;

  final SynthSound sound;

  // Notes are General MIDI drum keys; program is a kit.
  final bool percussion;

  const SynthesizeParamsEntity({
    required this.notes,
    required this.program,
    this.sound = SynthSound.soundFont,
    this.percussion = false,
  });
}
