import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../domain/dto/entities/lab/lab_cut_op_enum.dart';
import '../../domain/dto/entities/lab/lab_entity.dart';
import '../../domain/dto/params/lab/create_lab_experiment_params_entity.dart';
import '../../domain/repositories/lab_repository.dart';
import '../datasources/lab_datasource.dart';

class LabRepositoryImpl implements LabRepository {
  final LabDatasource datasource;

  const LabRepositoryImpl(this.datasource);

  static Future<Result<T>> _call<T>(Future<T> Function() run) async {
    try {
      return Result.success(await run());
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<List<LabExperimentSummaryEntity>>> getExperiments() =>
      _call(datasource.getExperiments);

  @override
  Future<Result<LabExperimentEntity>> getExperiment(String id) =>
      _call(() => datasource.getExperiment(id));

  @override
  Future<Result<LabExperimentEntity>> createExperiment(
    CreateLabExperimentParamsEntity params,
  ) => _call(() => datasource.createExperiment(params));

  @override
  Future<Result<LabExperimentEntity>> renameExperiment(
    String id,
    String name,
  ) => _call(() => datasource.renameExperiment(id, name));

  @override
  Future<Result<void>> deleteExperiment(String id) =>
      _call(() => datasource.deleteExperiment(id));

  @override
  Future<Result<LabExperimentEntity>> addCuts(
    String id,
    List<String> descriptions, {
    String? parent,
    LabCutOpEnum op = LabCutOpEnum.sam,
  }) => _call(
    () => datasource.addCuts(id, descriptions, parent: parent, op: op),
  );

  @override
  Future<Result<LabExperimentEntity>> rateCut(
    String id,
    String cutId, {
    int? rating,
    String? notes,
  }) => _call(
    () => datasource.rateCut(id, cutId, rating: rating, notes: notes),
  );

  @override
  Future<Result<LabExperimentEntity>> deleteCut(String id, String cutId) =>
      _call(() => datasource.deleteCut(id, cutId));

  @override
  Future<Result<LabExperimentEntity>> run(String id) =>
      _call(() => datasource.run(id));
}
