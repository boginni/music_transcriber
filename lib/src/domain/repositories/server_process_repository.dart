import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../dto/entities/transcription/server_process_entity.dart';

abstract interface class ServerProcessRepository {
  Stream<ServerProcessEntity> watch();

  Future<Result<void>> start();

  Future<Result<void>> stop();

  Future<Result<void>> restart();
}
