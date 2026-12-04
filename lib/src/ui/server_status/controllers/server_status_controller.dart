import '../../../domain/repositories/server_repository.dart';
import 'server_status_store.dart';

class ServerStatusController {
  final ServerRepository repository;
  final ServerStatusStore store;

  const ServerStatusController(this.repository, {required this.store});

  void connect() {
    repository.watchStatus(
      (status) => store.state = status == null
          ? ServerStatusStoreState.offline()
          : ServerStatusStoreState.online(status),
    );
  }

  void disconnect() => repository.stopWatchingStatus();

  // A failure (e.g. the GPU is busy) just leaves the models loaded, which
  // the live status shows.
  Future<void> freeGpu() async {
    await repository.unloadModels();
  }

  Future<void> cancelTask() async {
    final result = await repository.cancelTask();
    if (result.isFailure) {
      result.failure.throwError();
    }
  }
}
