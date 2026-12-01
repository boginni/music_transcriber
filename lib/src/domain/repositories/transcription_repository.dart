import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../dto/entities/transcription/history_entity.dart';
import '../dto/entities/transcription/instrument_detection_entity.dart';
import '../dto/entities/transcription/instrument_hint_entity.dart';
import '../dto/entities/transcription/recording_entity.dart';
import '../dto/entities/transcription/server_status_entity.dart';
import '../dto/entities/transcription/sheet_entity.dart';
import '../dto/entities/transcription/transcription_job_entity.dart';
import '../dto/params/transcription/transcription_params_entity.dart';

/// The local transcription server (see server/README.md).
abstract interface class TranscriptionRepository {
  /// Instruments MuScriptor can be told to look for.
  Future<Result<List<InstrumentHintEntity>>> getInstrumentHints();

  /// Saved transcriptions, newest first.
  Future<Result<List<TranscriptionJobEntity>>> getJobs();

  /// Reopens a saved transcription (its last sheet).
  Future<Result<SheetEntity>> openJob(String jobId);

  Future<Result<void>> deleteJob(String jobId);

  /// Uploads a recording and decodes it (seconds, no AI), to choose the
  /// part to transcribe.
  Future<Result<RecordingEntity>> openRecording(
    OpenRecordingParamsEntity params,
  );

  /// A saved job's whole recording, opened again.
  Future<Result<RecordingEntity>> openJobRecording(String jobId);

  /// Which instruments play in a part of a recording (seconds), to choose
  /// which of them to isolate.
  Future<Result<InstrumentDetectionEntity>> analyzeClip(
    AnalyzeClipParamsEntity params,
  );

  /// Runs the AI models on a part of a recording: minutes, most of it
  /// isolating instruments (about a fifth of the part's length each).
  Future<Result<SheetEntity>> transcribeClip(TranscribeClipParamsEntity params);

  /// Post-processing steps that can be run on a transcription.
  Future<Result<List<StepEntity>>> getSteps();

  /// Runs a step on a transcription's current notes (seconds, no AI): a new
  /// version, and the sheet rebuilt.
  Future<Result<SheetEntity>> runStep(String jobId, String stepId);

  /// Makes an earlier version of the notes current.
  Future<Result<SheetEntity>> restoreVersion(String jobId, int versionId);

  /// Unloads the AI models from the GPU now.
  Future<Result<void>> unloadModels();

  /// Stops the running analysis / transcription (within seconds): its
  /// request then fails and nothing is saved.
  Future<Result<void>> cancelTask();

  /// The server's GPU and progress, live. Ends or errors when the
  /// connection drops (the server isn't running).
  Stream<ServerStatusEntity> watchStatus();

  /// Seconds: no AI, just the sheet rebuilt from saved notes.
  Future<Result<SheetEntity>> rescore(RescoreParamsEntity params);

  Future<Result<void>> setInstrument(SetInstrumentParamsEntity params);
}
