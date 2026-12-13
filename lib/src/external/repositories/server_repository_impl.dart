import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../domain/repositories/server_repository.dart';
import '../datasources/server_datasource.dart';
import '../stores/reconnecting_stream_store.dart';

class ServerRepositoryImpl implements ServerRepository {
  final ServerDatasource datasource;
  final ReconnectingStreamStore<ServerStatusEntity> statusStream;

  const ServerRepositoryImpl(this.datasource, this.statusStream);

  @override
  void watchStatus(void Function(ServerStatusEntity? status) onStatus) =>
      statusStream.start(datasource.watchStatus, onStatus);

  @override
  void stopWatchingStatus() => statusStream.stop();

  @override
  Future<Result<void>> unloadModels() async {
    try {
      return Result.success(await datasource.unloadModels());
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }

  @override
  Future<Result<void>> cancelTask() async {
    try {
      return Result.success(await datasource.cancelTask());
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }
}
