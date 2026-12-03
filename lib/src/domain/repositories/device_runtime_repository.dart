import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../dto/entities/picked_file_entity.dart';

abstract interface class DeviceRuntimeRepository {
  Future<Result<void>> copyToClipboard(String text);

  Future<Result<String?>> getClipboardData();

  Future<Result<PickedFileEntity?>> pickFile({
    required String label,
    required List<String> extensions,
  });

  Future<Result<void>> openExternally(String url);
}
