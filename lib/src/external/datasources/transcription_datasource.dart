import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';

import '../../domain/dto/entities/transcription/history_entity.dart';
import '../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../domain/dto/entities/transcription/instrument_hint_entity.dart';
import '../../domain/dto/entities/transcription/project_entity.dart';
import '../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../domain/dto/entities/transcription/transcription_job_entity.dart';
import '../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../dto/models/transcription/history_model.dart';
import '../dto/models/transcription/instrument_detection_model.dart';
import '../dto/models/transcription/instrument_hint_model.dart';
import '../dto/models/transcription/project_model.dart';
import '../dto/models/transcription/recording_model.dart';
import '../dto/models/transcription/server_status_model.dart';
import '../dto/models/transcription/sheet_model.dart';
import '../dto/models/transcription/transcription_job_model.dart';
import '../dto/params/transcription/transcription_params_model.dart';
import '../interceptors/dio_failure_handling_interceptor.dart';

/// The local transcription server's API (see server/transcriber/api.py).
class TranscriptionDatasource {
  final Dio dio;

  /// Prefix for the file paths the server answers with.
  final String baseUrl;

  const TranscriptionDatasource(this.dio, {required this.baseUrl});

  /// Running the AI models: a long song with many instruments can take an
  /// hour. Progress comes over [watchStatus] meanwhile.
  static final _transcribing = Options(
    extra: {
      DioFailureHandlingInterceptor.receiveTimeoutKey: const Duration(
        hours: 6,
      ),
    },
  );

  SheetEntity _sheet(Response<dynamic> response) => SheetModel.fromJson(
    response.data as Map<String, dynamic>,
    baseUrl: baseUrl,
  );

  Future<List<InstrumentHintEntity>> getInstrumentHints() async {
    final response = await dio.get('/instruments');
    return [
      for (final i in (response.data as List).cast<Map<String, dynamic>>())
        InstrumentHintModel.fromJson(i),
    ];
  }

  // ------------------------------------------------------------- projects

  ProjectEntity _project(Response<dynamic> response) => ProjectModel.fromJson(
    response.data as Map<String, dynamic>,
    baseUrl: baseUrl,
  );

  Future<List<ProjectSummaryEntity>> getProjects() async {
    final response = await dio.get('/projects');
    return [
      for (final p in (response.data as List).cast<Map<String, dynamic>>())
        ProjectSummaryModel.fromJson(p),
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
      options: _transcribing, // uploading and decoding a long file
    );
    return _project(response);
  }

  Future<ProjectEntity> getProject(String projectId) async {
    return _project(await dio.get('/projects/$projectId'));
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

  // ---------------------------------------------------- analyses and jobs

  Future<InstrumentDetectionEntity> analyzeClip(
    AnalyzeClipParamsEntity params,
  ) async {
    final response = await dio.post(
      '/projects/${params.projectId}/clips/${params.clipId}/analyze',
      data: FormData.fromMap({'detector': params.detector.name}),
      options: _transcribing,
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
      options: _transcribing,
    );
    return _sheet(response);
  }

  Future<SheetEntity> openJob(String jobId) async {
    return _sheet(await dio.get('/jobs/$jobId'));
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

  // ------------------------------------------------------------- the sheet

  Future<List<StepEntity>> getSteps() async {
    final response = await dio.get('/steps');
    return [
      for (final s in (response.data as List).cast<Map<String, dynamic>>())
        StepModel.fromJson(s),
    ];
  }

  Future<SheetEntity> runStep(
    String jobId,
    String stepId, {
    double? value,
  }) async {
    return _sheet(
      await dio.post(
        '/jobs/$jobId/steps/$stepId',
        data: value == null ? null : FormData.fromMap({'value': '$value'}),
        options: _transcribing,
      ),
    );
  }

  Future<SheetEntity> restoreVersion(String jobId, int versionId) async {
    return _sheet(await dio.post('/jobs/$jobId/versions/$versionId/restore'));
  }

  Future<void> unloadModels() async {
    await dio.post('/gpu/unload');
  }

  Future<void> cancelTask() async {
    await dio.post('/task/cancel');
  }

  /// The server's GPU and progress, every half second while connected. Ends
  /// (or errors) when the connection drops.
  Stream<ServerStatusEntity> watchStatus() async* {
    final url = Uri.parse(baseUrl).replace(
      scheme: baseUrl.startsWith('https') ? 'wss' : 'ws',
      path: '/ws/status',
    );
    final socket = await WebSocket.connect(url.toString());
    try {
      await for (final message in socket) {
        yield ServerStatusModel.fromJson(
          jsonDecode(message as String) as Map<String, dynamic>,
        );
      }
    } finally {
      await socket.close();
    }
  }

  Future<SheetEntity> rescore(RescoreParamsEntity params) async {
    final response = await dio.post(
      '/jobs/${params.jobId}/score',
      data: FormData.fromMap(RescoreParamsModel.fromEntity(params).toJson()),
    );
    return _sheet(response);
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
