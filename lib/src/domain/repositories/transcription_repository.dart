import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../dto/entities/transcription/instrument_hint_entity.dart';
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

  /// Runs the AI models: minutes for a long song.
  Future<Result<SheetEntity>> transcribeFile(TranscribeFileParamsEntity params);

  Future<Result<SheetEntity>> transcribeAgain(
    TranscribeAgainParamsEntity params,
  );

  /// Seconds: no AI, just the sheet rebuilt from saved notes.
  Future<Result<SheetEntity>> rescore(RescoreParamsEntity params);

  Future<Result<void>> setInstrument(SetInstrumentParamsEntity params);
}
