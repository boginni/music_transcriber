import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../dto/entities/transcription/server_status_entity.dart';

abstract interface class ServerRepository {
  void watchStatus(void Function(ServerStatusEntity? status) onStatus);

  void stopWatchingStatus();

  Future<Result<void>> unloadModels();

  Future<Result<void>> cancelTask();
}
