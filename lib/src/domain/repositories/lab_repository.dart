import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../dto/entities/lab/lab_cut_op_enum.dart';
import '../dto/entities/lab/lab_entity.dart';
import '../dto/params/lab/create_lab_experiment_params_entity.dart';

abstract interface class LabRepository {
  Future<Result<List<LabExperimentSummaryEntity>>> getExperiments();

  Future<Result<LabExperimentEntity>> getExperiment(String id);

  Future<Result<LabExperimentEntity>> createExperiment(
    CreateLabExperimentParamsEntity params,
  );

  Future<Result<LabExperimentEntity>> renameExperiment(String id, String name);

  Future<Result<void>> deleteExperiment(String id);

  Future<Result<LabExperimentEntity>> addCuts(
    String id,
    List<String> descriptions, {
    String? parent,
    LabCutOpEnum op = LabCutOpEnum.sam,
  });

  /// Sets a cut's [rating], 1 to 5 or 0 for none.
  ///
  /// A null [rating] or [notes] leaves it as it was.
  Future<Result<LabExperimentEntity>> rateCut(
    String id,
    String cutId, {
    int? rating,
    String? notes,
  });

  Future<Result<LabExperimentEntity>> deleteCut(String id, String cutId);

  Future<Result<LabExperimentEntity>> run(String id);
}
