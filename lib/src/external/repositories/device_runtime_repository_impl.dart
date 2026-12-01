import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../domain/dto/entities/picked_file_entity.dart';
import '../../domain/repositories/device_runtime_repository.dart';
import '../datasources/device_runtime_datasource.dart';

class DeviceRuntimeRepositoryImpl implements DeviceRuntimeRepository {
  final DeviceRuntimeDatasource datasource;

  const DeviceRuntimeRepositoryImpl(this.datasource);

  @override
  Future<Result<void>> copyToClipboard(String text) async {
    try {
      await datasource.copyToClipboard(text);
      return const Result.success();
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<String?>> getClipboardData() async {
    try {
      return Result.success(await datasource.getClipboardData());
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<PickedFileEntity?>> pickFile({
    required String label,
    required List<String> extensions,
  }) async {
    try {
      return Result.success(
        await datasource.pickFile(label: label, extensions: extensions),
      );
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<void>> openExternally(String url) async {
    try {
      await datasource.openExternally(url);
      return const Result.success();
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }
}
