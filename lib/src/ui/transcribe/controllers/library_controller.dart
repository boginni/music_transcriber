import '../../../domain/repositories/transcription_repository.dart';
import 'library_store.dart';

/// The projects on the server, newest first.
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
    final result = await repository.getProjects();

    if (result.isFailure) {
      store.state = LibraryState.failure(result.failure);
      result.failure.throwError();
    }

    final projects = result.success;
    store.state = projects.isEmpty
        ? LibraryState.empty()
        : LibraryState.success(projects);
  }

  /// Deletes a project with everything in it.
  Future<void> delete(String projectId) async {
    final result = await repository.deleteProject(projectId);

    if (result.isFailure) {
      store.state = LibraryState.failure(result.failure);
      result.failure.throwError();
    }

    await load();
  }
}
