import 'package:dio/dio.dart';

import '../../domain/dto/entities/transcription/instrument_hint_entity.dart';
import '../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../domain/dto/entities/transcription/transcription_job_entity.dart';
import '../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../dto/models/transcription/instrument_hint_model.dart';
import '../dto/models/transcription/sheet_model.dart';
import '../dto/models/transcription/transcription_job_model.dart';
import '../dto/params/transcription/transcription_params_model.dart';

/// The local transcription server's HTTP API (see server/server.py).
class TranscriptionDatasource {
  final Dio dio;

  /// Prefix for the file paths the server answers with.
  final String baseUrl;

  const TranscriptionDatasource(this.dio, {required this.baseUrl});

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

  Future<List<TranscriptionJobEntity>> getJobs() async {
    final response = await dio.get('/jobs');
    return [
      for (final j in (response.data as List).cast<Map<String, dynamic>>())
        TranscriptionJobModel.fromJson(j),
    ];
  }

  Future<SheetEntity> openJob(String jobId) async {
    return _sheet(await dio.get('/jobs/$jobId'));
  }

  Future<void> deleteJob(String jobId) async {
    await dio.delete('/jobs/$jobId');
  }

  Future<SheetEntity> transcribeFile(TranscribeFileParamsEntity params) async {
    final options = TranscriptionOptionsModel.fromEntity(params.options);
    final response = await dio.post(
      '/transcribe',
      data: FormData.fromMap({
        'file': await MultipartFile.fromFile(
          params.file.path,
          filename: params.file.name,
        ),
        ...options.toJson(),
      }),
    );
    return _sheet(response);
  }

  Future<SheetEntity> transcribeAgain(
    TranscribeAgainParamsEntity params,
  ) async {
    final options = TranscriptionOptionsModel.fromEntity(params.options);
    final response = await dio.post(
      '/jobs/${params.jobId}/transcribe',
      data: FormData.fromMap(options.toJson()),
    );
    return _sheet(response);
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
