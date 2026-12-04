import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../domain/dto/entities/transcription/server_process_entity.dart';
import '../../domain/repositories/server_process_repository.dart';
import '../datasources/server_process_datasource.dart';

class ServerProcessRepositoryImpl implements ServerProcessRepository {
  final ServerProcessDatasource datasource;

  ServerProcessRepositoryImpl(this.datasource);

  StreamSubscription<ServerProcessEntity>? _subscription;

  @override
  void watch(void Function(ServerProcessEntity process) onChange) {
    unawaited(_subscription?.cancel());
    onChange(datasource.current);
    _subscription = datasource.changes.listen(onChange);
  }

  @override
  void stopWatching() {
    unawaited(_subscription?.cancel());
    _subscription = null;
  }

  @override
  Future<Result<void>> start() => _run(datasource.start);

  @override
  Future<Result<void>> stop() => _run(datasource.stop);

  @override
  Future<Result<void>> restart() => _run(() async {
    await datasource.stop();
    await datasource.start();
  });

  Future<Result<void>> _run(Future<void> Function() action) async {
    try {
      return Result.success(await action());
    } catch (e, s) {
      return Result.failureFromCatch(e, s);
    }
  }
}
