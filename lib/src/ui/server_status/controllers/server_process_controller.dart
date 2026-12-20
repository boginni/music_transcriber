import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/transcription/server_process_entity.dart';
import '../../../domain/dto/entities/transcription/server_process_phase_enum.dart';
import '../../../domain/repositories/server_process_repository.dart';
import 'server_process_store.dart';

class ServerProcessController {
  final ServerProcessRepository repository;
  final ServerProcessStore store;

  const ServerProcessController(this.repository, {required this.store});

  void connect() {
    disconnect();
    store.subscription = repository.watch().listen(_showProcess);
  }

  void disconnect() {
    unawaited(store.subscription?.cancel());
    store.subscription = null;
  }

  void _showProcess(ServerProcessEntity process) {
    store.state = switch (process.phase) {
      ServerProcessPhaseEnum.stopped => ServerProcessStoreState.stopped(),
      ServerProcessPhaseEnum.starting => ServerProcessStoreState.starting(),
      ServerProcessPhaseEnum.running => ServerProcessStoreState.running(),
      ServerProcessPhaseEnum.stopping => ServerProcessStoreState.stopping(),
      ServerProcessPhaseEnum.exited => ServerProcessStoreState.exited(
        process.exitCode ?? -1,
        process.log,
      ),
    };
  }

  Future<void> start() => _runAction(repository.start);

  Future<void> stop() => _runAction(repository.stop);

  Future<void> restart() => _runAction(repository.restart);

  Future<void> _runAction(Future<Result<void>> Function() action) async {
    final result = await action();

    if (result.isFailure) {
      result.failure.throwError();
    }
  }
}
