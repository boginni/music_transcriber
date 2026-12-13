import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../domain/dto/entities/transcription/server_process_entity.dart';
import '../../domain/repositories/server_process_repository.dart';
import '../architecture/datasource_calls.dart';
import '../datasources/server_process_datasource.dart';
import '../stores/subscription_store.dart';

class ServerProcessRepositoryImpl implements ServerProcessRepository {
  final ServerProcessDatasource datasource;

  final SubscriptionStore<ServerProcessEntity> subscription;

  const ServerProcessRepositoryImpl(this.datasource, this.subscription);

  @override
  void watch(void Function(ServerProcessEntity process) onChange) {
    subscription.cancel();
    onChange(datasource.store.current);
    subscription.listen(datasource.store.changes, onChange);
  }

  @override
  void stopWatching() => subscription.cancel();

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
