import 'package:dio/dio.dart';

import '../../domain/dto/entities/transcription/history_entity.dart';
import '../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../domain/dto/entities/transcription/instrument_hint_entity.dart';
import '../../domain/dto/entities/transcription/project_entity.dart';
import '../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../domain/dto/entities/transcription/transcription_job_entity.dart';
import '../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../dto/models/transcription/history_model.dart';
import '../dto/models/transcription/instrument_detection_model.dart';
import '../dto/models/transcription/instrument_hint_model.dart';
import '../dto/models/transcription/project_model.dart';
import '../dto/models/transcription/recording_model.dart';
import '../dto/models/transcription/sheet_model.dart';
import '../dto/models/transcription/transcription_job_model.dart';
import '../dto/params/transcription/transcription_params_model.dart';
import '../interceptors/dio_failure_handling_interceptor.dart';

/// The [Options] for calls that can take an hour on the GPU.
///
/// MEASURED: a long song with many instruments takes about an hour; progress
/// comes over the status socket, and uploading and decoding a long file is slow
/// too.
final _longTaskOptions = Options(
  extra: {
    DioFailureHandlingInterceptor.receiveTimeoutKey: const Duration(
      hours: 6,
    ),
  },
);

class TranscriptionDatasource {
  final Dio dio;

  final String baseUrl;

  const TranscriptionDatasource(this.dio, {required this.baseUrl});

  SheetEntity _sheetFrom(Response<dynamic> response) => SheetModel.fromJson(
    response.data as Map<String, dynamic>,
    baseUrl: baseUrl,
  );

  Future<List<InstrumentHintEntity>> getInstrumentHints() async {
    final response = await dio.get('/instruments');

    return [
      for (final hint in (response.data as List).cast<Map<String, dynamic>>())
        InstrumentHintModel.fromJson(hint),
    ];
  }

  ProjectEntity _projectFrom(Response<dynamic> response) =>
      ProjectModel.fromJson(
        response.data as Map<String, dynamic>,
        baseUrl: baseUrl,
      );

  Future<List<ProjectSummaryEntity>> getProjects() async {
    final response = await dio.get('/projects');

    return [
      for (final project
          in (response.data as List).cast<Map<String, dynamic>>())
        ProjectSummaryModel.fromJson(project),
    ];
  }

  Future<ProjectEntity> createProject(CreateProjectParamsEntity params) async {
    final response = await dio.post(
      '/projects',
      data: FormData.fromMap({
        'file': await MultipartFile.fromFile(
          params.file.path,
          filename: params.file.name,
        ),
      }),
      options: _longTaskOptions,
    );

    return _projectFrom(response);
  }

  Future<ProjectEntity> getProject(String projectId) async {
    return _projectFrom(await dio.get('/projects/$projectId'));
  }

  Future<void> renameProject(String projectId, String title) async {
    await dio.patch(
      '/projects/$projectId',
      data: FormData.fromMap({'title': title}),
    );
  }

  Future<void> deleteProject(String projectId) async {
    await dio.delete('/projects/$projectId');
  }

  Future<ProjectClipEntity> addClip(AddClipParamsEntity params) async {
    final response = await dio.post(
      '/projects/${params.projectId}/clips',
      data: FormData.fromMap(ClipModel.toForm(params.clip)),
    );

    return ProjectClipModel.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> renameClip(String projectId, String clipId, String name) async {
    await dio.patch(
      '/projects/$projectId/clips/$clipId',
      data: FormData.fromMap({'name': name}),
    );
  }

  Future<void> deleteClip(String projectId, String clipId) async {
    await dio.delete('/projects/$projectId/clips/$clipId');
  }

  Future<InstrumentDetectionEntity> analyzeClip(
    AnalyzeClipParamsEntity params,
  ) async {
    final response = await dio.post(
      '/projects/${params.projectId}/clips/${params.clipId}/analyze',
      data: FormData.fromMap({'detector': params.detector.name}),
      options: _longTaskOptions,
    );

    return InstrumentDetectionModel.fromJson(
      response.data as Map<String, dynamic>,
    );
  }

  Future<InstrumentDetectionEntity> getAnalysis(
    String projectId,
    String analysisId,
  ) async {
    final response = await dio.get('/projects/$projectId/analyses/$analysisId');

    return InstrumentDetectionModel.fromJson(
      response.data as Map<String, dynamic>,
    );
  }

  Future<void> renameAnalysis(
    String projectId,
    String analysisId,
    String name,
  ) async {
    await dio.patch(
      '/projects/$projectId/analyses/$analysisId',
      data: FormData.fromMap({'name': name}),
    );
  }

  Future<void> deleteAnalysis(String projectId, String analysisId) async {
    await dio.delete('/projects/$projectId/analyses/$analysisId');
  }

  Future<SheetEntity> transcribeClip(TranscribeClipParamsEntity params) async {
    final response = await dio.post(
      '/projects/${params.projectId}/clips/${params.clipId}/transcribe',
      data: FormData.fromMap({
        ...TranscriptionOptionsModel.fromEntity(params.options).toJson(),
        'analysis': ?params.analysisId,
      }),
      options: _longTaskOptions,
    );

    return _sheetFrom(response);
  }

  Future<SheetEntity> openJob(String jobId) async {
    return _sheetFrom(await dio.get('/jobs/$jobId'));
  }

  Future<TranscriptionJobEntity> renameJob(String jobId, String name) async {
    final response = await dio.patch(
      '/jobs/$jobId',
      data: FormData.fromMap({'name': name}),
    );

    return TranscriptionJobModel.fromJson(
      response.data as Map<String, dynamic>,
    );
  }

  Future<void> deleteJob(String jobId) async {
    await dio.delete('/jobs/$jobId');
  }

  Future<List<StepEntity>> getSteps() async {
    final response = await dio.get('/steps');

    return [
      for (final step in (response.data as List).cast<Map<String, dynamic>>())
        StepModel.fromJson(step),
    ];
  }

  Future<SheetEntity> runStep(
    String jobId,
    String stepId, {
    double? settingValue,
  }) async {
    return _sheetFrom(
      await dio.post(
        '/jobs/$jobId/steps/$stepId',
        data: settingValue == null
            ? null
            : FormData.fromMap({'value': '$settingValue'}),
        options: _longTaskOptions,
      ),
    );
  }

  Future<SheetEntity> transcribeDrums(String jobId) async {
    return _sheetFrom(
      await dio.post('/jobs/$jobId/drums', options: _longTaskOptions),
    );
  }

  Future<SheetEntity> restoreVersion(String jobId, int versionId) async {
    return _sheetFrom(
      await dio.post('/jobs/$jobId/versions/$versionId/restore'),
    );
  }

  Future<SheetEntity> rescore(RescoreParamsEntity params) async {
    final response = await dio.post(
      '/jobs/${params.jobId}/score',
      data: FormData.fromMap(RescoreParamsModel.fromEntity(params).toJson()),
    );

    return _sheetFrom(response);
  }

  Future<void> setInstrument(SetInstrumentParamsEntity params) async {
    await dio.post(
      '/jobs/${params.jobId}/instrument',
      data: FormData.fromMap(
        SetInstrumentParamsModel.fromEntity(params).toJson(),
      ),
    );
  }
}
