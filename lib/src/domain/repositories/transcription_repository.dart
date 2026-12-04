import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../dto/entities/transcription/history_entity.dart';
import '../dto/entities/transcription/instrument_detection_entity.dart';
import '../dto/entities/transcription/instrument_hint_entity.dart';
import '../dto/entities/transcription/project_entity.dart';
import '../dto/entities/transcription/sheet_entity.dart';
import '../dto/entities/transcription/transcription_job_entity.dart';
import '../dto/params/transcription/transcription_params_entity.dart';

abstract interface class TranscriptionRepository {
  Future<Result<List<InstrumentHintEntity>>> getInstrumentHints();

  // ------------------------------------------------------------- projects

  Future<Result<List<ProjectSummaryEntity>>> getProjects();

  Future<Result<ProjectEntity>> createProject(CreateProjectParamsEntity params);

  Future<Result<ProjectEntity>> getProject(String projectId);

  Future<Result<void>> renameProject(String projectId, String title);

  Future<Result<void>> deleteProject(String projectId);

  Future<Result<ProjectClipEntity>> addClip(AddClipParamsEntity params);

  Future<Result<void>> renameClip(String projectId, String clipId, String name);

  Future<Result<void>> deleteClip(String projectId, String clipId);

  // ---------------------------------------------------- analyses and jobs

  Future<Result<InstrumentDetectionEntity>> analyzeClip(
    AnalyzeClipParamsEntity params,
  );

  Future<Result<InstrumentDetectionEntity>> getAnalysis(
    String projectId,
    String analysisId,
  );

  Future<Result<void>> renameAnalysis(
    String projectId,
    String analysisId,
    String name,
  );

  Future<Result<void>> deleteAnalysis(String projectId, String analysisId);

  Future<Result<SheetEntity>> transcribeClip(TranscribeClipParamsEntity params);

  Future<Result<SheetEntity>> openJob(String jobId);

  Future<Result<TranscriptionJobEntity>> renameJob(String jobId, String name);

  Future<Result<void>> deleteJob(String jobId);

  // ------------------------------------------------------------- the sheet

  Future<Result<List<StepEntity>>> getSteps();

  Future<Result<SheetEntity>> runStep(
    String jobId,
    String stepId, {
    double? value,
  });

  Future<Result<SheetEntity>> restoreVersion(String jobId, int versionId);

  Future<Result<SheetEntity>> transcribeDrums(String jobId);

  Future<Result<SheetEntity>> rescore(RescoreParamsEntity params);

  Future<Result<void>> setInstrument(SetInstrumentParamsEntity params);
}
