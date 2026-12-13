import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../domain/dto/entities/lab/lab_cut_op_enum.dart';
import '../../domain/dto/entities/lab/lab_entity.dart';
import '../../domain/dto/params/lab/create_lab_experiment_params_entity.dart';
import '../../domain/repositories/lab_repository.dart';
import '../architecture/datasource_calls.dart';
import '../datasources/lab_datasource.dart';

class LabRepositoryImpl implements LabRepository {
  final LabDatasource datasource;

  const LabRepositoryImpl(this.datasource);

  @override
  Future<Result<List<LabExperimentSummaryEntity>>> getExperiments() =>
      resultOf(datasource.getExperiments);

  @override
  Future<Result<LabExperimentEntity>> getExperiment(String id) =>
      resultOf(() => datasource.getExperiment(id));

  @override
  Future<Result<LabExperimentEntity>> createExperiment(
    CreateLabExperimentParamsEntity params,
  ) => resultOf(() => datasource.createExperiment(params));

  @override
  Future<Result<LabExperimentEntity>> renameExperiment(
    String id,
    String name,
  ) => resultOf(() => datasource.renameExperiment(id, name));

  @override
  Future<Result<void>> deleteExperiment(String id) =>
      resultOf(() => datasource.deleteExperiment(id));

  @override
  Future<Result<LabExperimentEntity>> addCuts(
    String id,
    List<String> descriptions, {
    String? parent,
    LabCutOpEnum op = LabCutOpEnum.sam,
  }) => resultOf(
    () => datasource.addCuts(id, descriptions, parent: parent, op: op),
  );

  @override
  Future<Result<LabExperimentEntity>> rateCut(
    String id,
    String cutId, {
    int? rating,
    String? notes,
  }) => resultOf(
    () => datasource.rateCut(id, cutId, rating: rating, notes: notes),
  );

  @override
  Future<Result<LabExperimentEntity>> deleteCut(String id, String cutId) =>
      resultOf(() => datasource.deleteCut(id, cutId));

  @override
  Future<Result<LabExperimentEntity>> run(String id) =>
      resultOf(() => datasource.run(id));
}
