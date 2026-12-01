import '../../../domain/repositories/transcription_repository.dart';
import 'library_store.dart';

/// The saved transcriptions on the server.
class LibraryController {
  final LibraryStore store;
  final TranscriptionRepository repository;

  const LibraryController(this.repository, {required this.store});

  Future<void> init() async {
    if (store.state is LibraryInitialState) {
      await load();
    }
  }

  Future<void> load() async {
    if (store.state is! LibrarySuccessState) {
      store.state = LibraryState.loading();
    }
    final result = await repository.getJobs();

    if (result.isFailure) {
      store.state = LibraryState.failure(result.failure);
      result.failure.throwError();
    }

    final jobs = result.success;
    store.state = jobs.isEmpty
        ? LibraryState.empty()
        : LibraryState.success(jobs);
  }

  Future<void> delete(String jobId) async {
    final result = await repository.deleteJob(jobId);

    if (result.isFailure) {
      store.state = LibraryState.failure(result.failure);
      result.failure.throwError();
    }

    await load();
  }
}
