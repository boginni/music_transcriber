import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:flutter/foundation.dart';

import '../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../domain/repositories/server_repository.dart';
import '../datasources/server_datasource.dart';

const _reconnectAfter = Duration(seconds: 3);

class ServerRepositoryImpl implements ServerRepository {
  final ServerDatasource datasource;

  const ServerRepositoryImpl(this.datasource);

  @override
  Stream<ServerStatusEntity?> watchStatus() async* {
    while (true) {
      try {
        await for (final status in datasource.watchStatus()) {
          yield status;
        }
      } catch (error) {
        debugPrint('The server status dropped: $error');
      }

      yield null;
      await Future<void>.delayed(_reconnectAfter);
    }
  }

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
