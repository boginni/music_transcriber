import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../domain/dto/entities/transcription/history_entity.dart';
import '../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../domain/dto/entities/transcription/instrument_hint_entity.dart';
import '../../domain/dto/entities/transcription/project_entity.dart';
import '../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../domain/dto/entities/transcription/transcription_job_entity.dart';
import '../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../domain/repositories/transcription_repository.dart';
import '../architecture/datasource_calls.dart';
import '../datasources/transcription_datasource.dart';

class TranscriptionRepositoryImpl implements TranscriptionRepository {
  final TranscriptionDatasource datasource;

  const TranscriptionRepositoryImpl(this.datasource);

  @override
  Future<Result<List<InstrumentHintEntity>>> getInstrumentHints() =>
      resultOf(datasource.getInstrumentHints);

  @override
  Future<Result<List<ProjectSummaryEntity>>> getProjects() =>
      resultOf(datasource.getProjects);

  @override
  Future<Result<ProjectEntity>> createProject(
    CreateProjectParamsEntity params,
  ) => resultOf(() => datasource.createProject(params));

  @override
  Future<Result<ProjectEntity>> getProject(String projectId) =>
      resultOf(() => datasource.getProject(projectId));

  @override
  Future<Result<void>> renameProject(String projectId, String title) =>
      resultOf(() => datasource.renameProject(projectId, title));

  @override
  Future<Result<void>> deleteProject(String projectId) =>
      resultOf(() => datasource.deleteProject(projectId));

  @override
  Future<Result<ProjectClipEntity>> addClip(AddClipParamsEntity params) =>
      resultOf(() => datasource.addClip(params));

  @override
  Future<Result<void>> renameClip(
    String projectId,
    String clipId,
    String name,
  ) => resultOf(() => datasource.renameClip(projectId, clipId, name));

  @override
  Future<Result<void>> deleteClip(String projectId, String clipId) =>
      resultOf(() => datasource.deleteClip(projectId, clipId));

  @override
  Future<Result<InstrumentDetectionEntity>> analyzeClip(
    AnalyzeClipParamsEntity params,
  ) => resultOf(() => datasource.analyzeClip(params));

  @override
  Future<Result<InstrumentDetectionEntity>> getAnalysis(
    String projectId,
    String analysisId,
  ) => resultOf(() => datasource.getAnalysis(projectId, analysisId));

  @override
  Future<Result<void>> renameAnalysis(
    String projectId,
    String analysisId,
    String name,
  ) => resultOf(
    () => datasource.renameAnalysis(projectId, analysisId, name),
  );

  @override
  Future<Result<void>> deleteAnalysis(String projectId, String analysisId) =>
      resultOf(() => datasource.deleteAnalysis(projectId, analysisId));

  @override
  Future<Result<SheetEntity>> transcribeClip(
    TranscribeClipParamsEntity params,
  ) => resultOf(() => datasource.transcribeClip(params));

  @override
  Future<Result<SheetEntity>> openJob(String jobId) =>
      resultOf(() => datasource.openJob(jobId));

  @override
  Future<Result<TranscriptionJobEntity>> renameJob(String jobId, String name) =>
      resultOf(() => datasource.renameJob(jobId, name));

  @override
  Future<Result<void>> deleteJob(String jobId) =>
      resultOf(() => datasource.deleteJob(jobId));

  @override
  Future<Result<List<StepEntity>>> getSteps() => resultOf(datasource.getSteps);

  @override
  Future<Result<SheetEntity>> runStep(
    String jobId,
    String stepId, {
    double? settingValue,
  }) => resultOf(
    () => datasource.runStep(jobId, stepId, settingValue: settingValue),
  );

  @override
  Future<Result<SheetEntity>> restoreVersion(String jobId, int versionId) =>
      resultOf(() => datasource.restoreVersion(jobId, versionId));

  @override
  Future<Result<SheetEntity>> transcribeDrums(String jobId) =>
      resultOf(() => datasource.transcribeDrums(jobId));

  @override
  Future<Result<SheetEntity>> rescore(RescoreParamsEntity params) =>
      resultOf(() => datasource.rescore(params));

  @override
  Future<Result<void>> setInstrument(SetInstrumentParamsEntity params) =>
      resultOf(() => datasource.setInstrument(params));
}
