import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../domain/dto/entities/transcription/history_entity.dart';
import '../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../domain/dto/entities/transcription/instrument_hint_entity.dart';
import '../../domain/dto/entities/transcription/project_entity.dart';
import '../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../domain/dto/entities/transcription/transcription_job_entity.dart';
import '../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../domain/repositories/transcription_repository.dart';
import '../datasources/transcription_datasource.dart';

class TranscriptionRepositoryImpl implements TranscriptionRepository {
  final TranscriptionDatasource datasource;

  const TranscriptionRepositoryImpl(this.datasource);

  /// The datasource's answer, or the failure it threw.
  static Future<Result<T>> _call<T>(Future<T> Function() run) async {
    try {
      return Result.success(await run());
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<List<InstrumentHintEntity>>> getInstrumentHints() =>
      _call(datasource.getInstrumentHints);

  @override
  Future<Result<List<ProjectSummaryEntity>>> getProjects() =>
      _call(datasource.getProjects);

  @override
  Future<Result<ProjectEntity>> createProject(
    CreateProjectParamsEntity params,
  ) => _call(() => datasource.createProject(params));

  @override
  Future<Result<ProjectEntity>> getProject(String projectId) =>
      _call(() => datasource.getProject(projectId));

  @override
  Future<Result<void>> renameProject(String projectId, String title) =>
      _call(() => datasource.renameProject(projectId, title));

  @override
  Future<Result<void>> deleteProject(String projectId) =>
      _call(() => datasource.deleteProject(projectId));

  @override
  Future<Result<ProjectClipEntity>> addClip(AddClipParamsEntity params) =>
      _call(() => datasource.addClip(params));

  @override
  Future<Result<void>> renameClip(
    String projectId,
    String clipId,
    String name,
  ) => _call(() => datasource.renameClip(projectId, clipId, name));

  @override
  Future<Result<void>> deleteClip(String projectId, String clipId) =>
      _call(() => datasource.deleteClip(projectId, clipId));

  @override
  Future<Result<InstrumentDetectionEntity>> analyzeClip(
    AnalyzeClipParamsEntity params,
  ) => _call(() => datasource.analyzeClip(params));

  @override
  Future<Result<InstrumentDetectionEntity>> getAnalysis(
    String projectId,
    String analysisId,
  ) => _call(() => datasource.getAnalysis(projectId, analysisId));

  @override
  Future<Result<void>> renameAnalysis(
    String projectId,
    String analysisId,
    String name,
  ) => _call(() => datasource.renameAnalysis(projectId, analysisId, name));

  @override
  Future<Result<void>> deleteAnalysis(String projectId, String analysisId) =>
      _call(() => datasource.deleteAnalysis(projectId, analysisId));

  @override
  Future<Result<SheetEntity>> transcribeClip(
    TranscribeClipParamsEntity params,
  ) => _call(() => datasource.transcribeClip(params));

  @override
  Future<Result<SheetEntity>> openJob(String jobId) =>
      _call(() => datasource.openJob(jobId));

  @override
  Future<Result<TranscriptionJobEntity>> renameJob(String jobId, String name) =>
      _call(() => datasource.renameJob(jobId, name));

  @override
  Future<Result<void>> deleteJob(String jobId) =>
      _call(() => datasource.deleteJob(jobId));

  @override
  Future<Result<List<StepEntity>>> getSteps() => _call(datasource.getSteps);

  @override
  Future<Result<SheetEntity>> runStep(
    String jobId,
    String stepId, {
    double? value,
  }) => _call(() => datasource.runStep(jobId, stepId, value: value));

  @override
  Future<Result<SheetEntity>> restoreVersion(String jobId, int versionId) =>
      _call(() => datasource.restoreVersion(jobId, versionId));

  @override
  Future<Result<SheetEntity>> rescore(RescoreParamsEntity params) =>
      _call(() => datasource.rescore(params));

  @override
  Future<Result<void>> setInstrument(SetInstrumentParamsEntity params) =>
      _call(() => datasource.setInstrument(params));

  @override
  Future<Result<void>> unloadModels() => _call(datasource.unloadModels);

  @override
  Future<Result<void>> cancelTask() => _call(datasource.cancelTask);

  @override
  Stream<ServerStatusEntity> watchStatus() => datasource.watchStatus();
}
