import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/repositories/server_repository.dart';
import 'server_status_store.dart';

class ServerStatusController {
  final ServerRepository repository;
  final ServerStatusStore store;

  const ServerStatusController(this.repository, {required this.store});

  void connect() {
    disconnect();
    store.subscription = repository.watchStatus().listen(
      (status) => store.status = status,
    );
  }

  void disconnect() {
    unawaited(store.subscription?.cancel());
    store.subscription = null;
  }

  /// Frees the GPU; on failure the models stay, as [ServerStatusStore] shows.
  Future<void> freeGpu() async {
    final unloadResult = await repository.unloadModels();

    if (unloadResult.isFailure) {
      debugPrint('The GPU was not freed: ${unloadResult.failure}');
    }
  }

  Future<void> cancelTask() async {
    final result = await repository.cancelTask();

    if (result.isFailure) {
      result.failure.throwError();
    }
  }
}
