import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../dto/entities/lab/lab_entity.dart';

/// The SAM description lab: try descriptions on a clip, listen, rate.
abstract interface class LabRepository {
  Future<Result<List<LabExperimentSummaryEntity>>> getExperiments();

  Future<Result<LabExperimentEntity>> getExperiment(String id);

  Future<Result<LabExperimentEntity>> createExperiment(
    CreateLabExperimentParamsEntity params,
  );

  Future<Result<LabExperimentEntity>> renameExperiment(String id, String name);

  Future<Result<void>> deleteExperiment(String id);

  /// More descriptions to try (pending until run).
  Future<Result<LabExperimentEntity>> addCuts(
    String id,
    List<String> descriptions,
  );

  /// [rating] 1..5 (0: none); null leaves it (same for [notes]).
  Future<Result<LabExperimentEntity>> rateCut(
    String id,
    String cutId, {
    int? rating,
    String? notes,
  });

  Future<Result<LabExperimentEntity>> deleteCut(String id, String cutId);

  /// Extracts every description not done yet (minutes, GPU).
  Future<Result<LabExperimentEntity>> run(String id);
}
