import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../dto/entities/transcription/history_entity.dart';
import '../dto/entities/transcription/instrument_detection_entity.dart';
import '../dto/entities/transcription/instrument_hint_entity.dart';
import '../dto/entities/transcription/project_entity.dart';
import '../dto/entities/transcription/server_status_entity.dart';
import '../dto/entities/transcription/sheet_entity.dart';
import '../dto/entities/transcription/transcription_job_entity.dart';
import '../dto/params/transcription/transcription_params_entity.dart';

/// The local transcription server (see server/README.md).
abstract interface class TranscriptionRepository {
  /// Instruments MuScriptor can be told to look for.
  Future<Result<List<InstrumentHintEntity>>> getInstrumentHints();

  // ------------------------------------------------------------- projects

  /// Every project, newest first.
  Future<Result<List<ProjectSummaryEntity>>> getProjects();

  /// Uploads a recording and decodes it (seconds, no AI): a new project.
  Future<Result<ProjectEntity>> createProject(CreateProjectParamsEntity params);

  /// A project with its clips, analyses and transcriptions.
  Future<Result<ProjectEntity>> getProject(String projectId);

  Future<Result<void>> renameProject(String projectId, String title);

  /// Deletes a project with everything in it.
  Future<Result<void>> deleteProject(String projectId);

  /// A part of the recording as a clip (the existing one for the same part).
  Future<Result<ProjectClipEntity>> addClip(AddClipParamsEntity params);

  Future<Result<void>> renameClip(String projectId, String clipId, String name);

  /// Deletes a clip with its analyses and transcriptions.
  Future<Result<void>> deleteClip(String projectId, String clipId);

  // ---------------------------------------------------- analyses and jobs

  /// Which instruments play in a clip (seconds), to choose how to transcribe
  /// it; saved with the project.
  Future<Result<InstrumentDetectionEntity>> analyzeClip(
    AnalyzeClipParamsEntity params,
  );

  /// A saved analysis, to transcribe from it again.
  Future<Result<InstrumentDetectionEntity>> getAnalysis(
    String projectId,
    String analysisId,
  );

  Future<Result<void>> renameAnalysis(
    String projectId,
    String analysisId,
    String name,
  );

  /// Its transcriptions stay.
  Future<Result<void>> deleteAnalysis(String projectId, String analysisId);

  /// Runs the AI models on a clip: minutes, most of it isolating
  /// instruments (about a fifth of the clip's length each).
  Future<Result<SheetEntity>> transcribeClip(TranscribeClipParamsEntity params);

  /// Reopens a transcription (its last sheet).
  Future<Result<SheetEntity>> openJob(String jobId);

  Future<Result<TranscriptionJobEntity>> renameJob(String jobId, String name);

  Future<Result<void>> deleteJob(String jobId);

  // ------------------------------------------------------------- the sheet

  /// Post-processing steps that can be run on a transcription.
  Future<Result<List<StepEntity>>> getSteps();

  /// Runs a step on a transcription's current notes (seconds, no AI): a new
  /// version, and the sheet rebuilt.
  /// [value]: the step's setting (null: its default).
  Future<Result<SheetEntity>> runStep(
    String jobId,
    String stepId, {
    double? value,
  });

  /// Makes an earlier version of the notes current.
  Future<Result<SheetEntity>> restoreVersion(String jobId, int versionId);

  /// Seconds: no AI, just the sheet rebuilt from saved notes.
  Future<Result<SheetEntity>> rescore(RescoreParamsEntity params);

  Future<Result<void>> setInstrument(SetInstrumentParamsEntity params);

  // ------------------------------------------------------------ the server

  /// Unloads the AI models from the GPU now.
  Future<Result<void>> unloadModels();

  /// Stops the running analysis / transcription (within seconds): its
  /// request then fails and nothing is saved.
  Future<Result<void>> cancelTask();

  /// The server's GPU and progress, live. Ends or errors when the
  /// connection drops (the server isn't running).
  Stream<ServerStatusEntity> watchStatus();
}
