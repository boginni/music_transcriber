import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/transcription/server_process_entity.dart';
import '../../../domain/repositories/server_process_repository.dart';
import 'server_process_store.dart';

class ServerProcessController {
  final ServerProcessRepository repository;
  final ServerProcessStore store;

  const ServerProcessController(this.repository, {required this.store});

  void connect() => repository.watch(
    (process) => store.state = switch (process.phase) {
      ServerProcessPhase.stopped => ServerProcessStoreState.stopped(),
      ServerProcessPhase.starting => ServerProcessStoreState.starting(),
      ServerProcessPhase.running => ServerProcessStoreState.running(),
      ServerProcessPhase.stopping => ServerProcessStoreState.stopping(),
      ServerProcessPhase.exited => ServerProcessStoreState.exited(
        process.exitCode ?? -1,
        process.log,
      ),
    },
  );

  void disconnect() => repository.stopWatching();

  Future<void> start() => _run(repository.start);

  Future<void> stop() => _run(repository.stop);

  Future<void> restart() => _run(repository.restart);

  Future<void> _run(Future<Result<void>> Function() action) async {
    final result = await action();
    if (result.isFailure) {
      result.failure.throwError();
    }
  }
}
