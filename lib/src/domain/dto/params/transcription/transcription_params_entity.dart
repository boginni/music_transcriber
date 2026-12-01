import 'dart:typed_data';

import '../../entities/picked_file_entity.dart';
import '../../entities/transcription/transcription_engine.dart';

/// How to transcribe a recording.
class TranscriptionOptionsEntity {
  final TranscriptionEngine engine;

  /// Split the recording into instruments (Demucs) first.
  final bool separate;
  final bool simplify;

  /// MuScriptor: batch chunks, ~2.5x faster, slightly worse at chunk edges.
  final bool fast;

  /// MuScriptor on the raw recording: instrument ids the song contains
  /// (empty = detect any).
  final List<String> hints;

  const TranscriptionOptionsEntity({
    this.engine = TranscriptionEngine.muscriptor,
    this.separate = false,
    this.simplify = true,
    this.fast = false,
    this.hints = const [],
  });
}

/// Transcribe a new recording.
class TranscribeFileParamsEntity {
  final PickedFileEntity file;
  final TranscriptionOptionsEntity options;

  const TranscribeFileParamsEntity({required this.file, required this.options});
}

/// Transcribe a saved job's recording again (as a new job).
class TranscribeAgainParamsEntity {
  final String jobId;
  final TranscriptionOptionsEntity options;

  const TranscribeAgainParamsEntity({
    required this.jobId,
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
