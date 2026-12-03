import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../domain/dto/entities/transcription/server_status_entity.dart';
import '../../domain/repositories/server_repository.dart';
import '../datasources/server_datasource.dart';

class ServerRepositoryImpl implements ServerRepository {
  final ServerDatasource datasource;
  final Duration retryAfter;

  ServerRepositoryImpl(
    this.datasource, {
    this.retryAfter = const Duration(seconds: 3),
  });

  StreamSubscription<ServerStatusEntity>? _subscription;
  Timer? _retry;
  bool _watching = false;

  @override
  void watchStatus(void Function(ServerStatusEntity? status) onStatus) {
    _watching = true;
    _connect(onStatus);
  }

  void _connect(void Function(ServerStatusEntity? status) onStatus) {
    if (!_watching || _subscription != null) {
      return;
    }
    void lost() {
      _subscription = null;
      onStatus(null);
      if (_watching) {
        _retry = Timer(retryAfter, () => _connect(onStatus));
      }
    }

    _subscription = datasource.watchStatus().listen(
      onStatus,
      onError: (Object _) => lost(),
      onDone: lost,
      cancelOnError: true,
    );
  }

  @override
  void stopWatchingStatus() {
    _watching = false;
    _retry?.cancel();
    _retry = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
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
