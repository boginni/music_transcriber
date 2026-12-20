import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../domain/dto/entities/transcription/server_process_entity.dart';
import '../../domain/repositories/server_process_repository.dart';
import '../architecture/datasource_calls.dart';
import '../datasources/server_process_datasource.dart';

class ServerProcessRepositoryImpl implements ServerProcessRepository {
  final ServerProcessDatasource datasource;

  const ServerProcessRepositoryImpl(this.datasource);

  @override
  Stream<ServerProcessEntity> watch() async* {
    yield datasource.store.current;
    yield* datasource.store.changes.stream;
  }

  @override
  Future<Result<void>> start() => resultOf(datasource.start);

  @override
  Future<Result<void>> stop() => resultOf(datasource.stop);

  @override
  Future<Result<void>> restart() => resultOf(() async {
    await datasource.stop();
    await datasource.start();
  });
}
