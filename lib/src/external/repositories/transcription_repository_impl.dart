import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../domain/dto/entities/transcription/history_entity.dart';
import '../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../domain/dto/entities/transcription/instrument_hint_entity.dart';
import '../../domain/dto/entities/transcription/recording_entity.dart';
import '../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../domain/dto/entities/transcription/transcription_job_entity.dart';
import '../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../domain/repositories/transcription_repository.dart';
import '../datasources/transcription_datasource.dart';

class TranscriptionRepositoryImpl implements TranscriptionRepository {
  final TranscriptionDatasource datasource;

  const TranscriptionRepositoryImpl(this.datasource);

  @override
  Future<Result<List<InstrumentHintEntity>>> getInstrumentHints() async {
    try {
      return Result.success(await datasource.getInstrumentHints());
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<List<TranscriptionJobEntity>>> getJobs() async {
    try {
      return Result.success(await datasource.getJobs());
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<SheetEntity>> openJob(String jobId) async {
    try {
      return Result.success(await datasource.openJob(jobId));
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<void>> deleteJob(String jobId) async {
    try {
      await datasource.deleteJob(jobId);
      return const Result.success();
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<RecordingEntity>> openRecording(
    OpenRecordingParamsEntity params,
  ) async {
    try {
      return Result.success(await datasource.openRecording(params));
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<RecordingEntity>> openJobRecording(String jobId) async {
    try {
      return Result.success(await datasource.openJobRecording(jobId));
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<InstrumentDetectionEntity>> analyzeClip(
    AnalyzeClipParamsEntity params,
  ) async {
    try {
      return Result.success(await datasource.analyzeClip(params));
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<SheetEntity>> transcribeClip(
    TranscribeClipParamsEntity params,
  ) async {
    try {
      return Result.success(await datasource.transcribeClip(params));
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<List<StepEntity>>> getSteps() async {
    try {
      return Result.success(await datasource.getSteps());
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<SheetEntity>> runStep(String jobId, String stepId) async {
    try {
      return Result.success(await datasource.runStep(jobId, stepId));
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<SheetEntity>> restoreVersion(
    String jobId,
    int versionId,
  ) async {
    try {
      return Result.success(await datasource.restoreVersion(jobId, versionId));
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<void>> unloadModels() async {
    try {
      await datasource.unloadModels();
      return const Result.success();
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<void>> cancelTask() async {
    try {
      await datasource.cancelTask();
      return const Result.success();
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Stream<ServerStatusEntity> watchStatus() => datasource.watchStatus();

  @override
  Future<Result<SheetEntity>> rescore(RescoreParamsEntity params) async {
    try {
      return Result.success(await datasource.rescore(params));
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<void>> setInstrument(SetInstrumentParamsEntity params) async {
    try {
      await datasource.setInstrument(params);
      return const Result.success();
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }
}
