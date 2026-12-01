import 'dart:typed_data';

import '../../entities/picked_file_entity.dart';
import '../../entities/transcription/recording_entity.dart';
import '../../entities/transcription/separation_mode.dart';
import '../../entities/transcription/transcription_engine.dart';

/// Whether instrument hints mean anything for these options: MuScriptor
/// hearing the raw recording looks for them (YourMT3 names its broad classes
/// after them), and instrument separation cuts them out. Demucs stems are
/// fixed.
bool optionsUseHints(TranscriptionEngine engine, SeparationMode separation) {
  return switch (separation) {
    SeparationMode.instruments => true,
    SeparationMode.none => engine != TranscriptionEngine.piano,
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

  const TranscriptionOptionsEntity({
    this.engine = TranscriptionEngine.muscriptor,
    this.separation = SeparationMode.instruments,
    this.simplify = true,
    this.fast = false,
    this.hints = const [],
  });

  TranscriptionOptionsEntity withHints(List<String> hints) =>
      TranscriptionOptionsEntity(
        engine: engine,
        separation: separation,
        simplify: simplify,
        fast: fast,
        hints: hints,
      );
}

/// Open a picked recording on the server, to choose the part to transcribe.
class OpenRecordingParamsEntity {
  final PickedFileEntity file;

  const OpenRecordingParamsEntity({required this.file});
}

/// Find the instruments playing in a part of an opened recording.
class AnalyzeClipParamsEntity {
  final String recordingId;
  final ClipEntity clip;

  const AnalyzeClipParamsEntity({
    required this.recordingId,
    required this.clip,
  });
}

/// Transcribe a part of an opened recording. With
/// [SeparationMode.instruments], `options.hints` are the instruments chosen
/// from its detection: exactly those are isolated.
class TranscribeClipParamsEntity {
  final String recordingId;
  final ClipEntity clip;
  final TranscriptionOptionsEntity options;

  const TranscribeClipParamsEntity({
    required this.recordingId,
    required this.clip,
    required this.options,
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
