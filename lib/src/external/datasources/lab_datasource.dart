import 'package:dio/dio.dart';

import '../../domain/dto/entities/lab/lab_entity.dart';
import '../../domain/dto/params/lab/create_lab_experiment_params_entity.dart';
import '../dto/models/lab/lab_model.dart';
import '../interceptors/dio_failure_handling_interceptor.dart';

/// The server's SAM description lab (`/lab`, see server/transcriber/lab.py).
class LabDatasource {
  final Dio dio;

  /// Prefix for the file paths the server answers with.
  final String baseUrl;

  const LabDatasource(this.dio, {required this.baseUrl});

  /// Extracting many descriptions takes minutes.
  static final _running = Options(
    extra: {
      DioFailureHandlingInterceptor.receiveTimeoutKey: const Duration(
        hours: 2,
      ),
    },
  );

  LabExperimentEntity _experiment(Response<dynamic> response) =>
      LabExperimentModel.fromJson(
        response.data as Map<String, dynamic>,
        baseUrl: baseUrl,
      );

  static String _s(Duration d) => '${d.inMicroseconds / 1e6}';

  Future<List<LabExperimentSummaryEntity>> getExperiments() async {
    final response = await dio.get('/lab');
    return [
      for (final e in (response.data as List).cast<Map<String, dynamic>>())
        LabExperimentSummaryModel.fromJson(e),
    ];
  }

  Future<LabExperimentEntity> getExperiment(String id) async =>
      _experiment(await dio.get('/lab/$id'));

  Future<LabExperimentEntity> createExperiment(
    CreateLabExperimentParamsEntity params,
  ) async => _experiment(
    await dio.post(
      '/lab',
      data: FormData.fromMap({
        'project_id': params.projectId,
        'start': _s(params.start),
        'end': _s(params.end),
        'name': params.name,
        'isolator': params.isolator.name,
        'descriptions': params.descriptions.join('\n'),
      }),
    ),
  );

  Future<LabExperimentEntity> renameExperiment(String id, String name) async =>
      _experiment(
        await dio.patch('/lab/$id', data: FormData.fromMap({'name': name})),
      );

  Future<void> deleteExperiment(String id) async {
    await dio.delete('/lab/$id');
  }

  Future<LabExperimentEntity> addCuts(
    String id,
    List<String> descriptions, {
    String? parent,
    LabCutOp op = LabCutOp.sam,
  }) async => _experiment(
    await dio.post(
      '/lab/$id/cuts',
      data: FormData.fromMap({
        'descriptions': descriptions.join('\n'),
        'parent': parent ?? '',
        'op': op.toJson(),
      }),
    ),
  );

  Future<LabExperimentEntity> rateCut(
    String id,
    String cutId, {
    int? rating,
    String? notes,
  }) async => _experiment(
    await dio.patch(
      '/lab/$id/cuts/$cutId',
      data: FormData.fromMap({
        if (rating != null) 'rating': '$rating',
        'notes': ?notes,
      }),
    ),
  );

  Future<LabExperimentEntity> deleteCut(String id, String cutId) async =>
      _experiment(await dio.delete('/lab/$id/cuts/$cutId'));

  Future<LabExperimentEntity> run(String id) async =>
      _experiment(await dio.post('/lab/$id/run', options: _running));
}
