import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../dto/entities/transcription/server_status_entity.dart';

abstract interface class ServerRepository {
  /// Watches the [ServerStatusEntity], null while disconnected, reconnecting after each drop.
  Stream<ServerStatusEntity?> watchStatus();

  Future<Result<void>> unloadModels();

  Future<Result<void>> cancelTask();
}
