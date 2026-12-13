import '../../../domain/repositories/device_runtime_repository.dart';
import '../../../domain/repositories/transcription_repository.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../server_status/controllers/server_process_controller.dart';
import '../../server_status/controllers/server_status_controller.dart';
import 'projects_store.dart';

const _audioExtensions = ['mp3', 'wav', 'flac', 'ogg', 'm4a'];

class ProjectsController {
  final TranscriptionRepository repository;
  final DeviceRuntimeRepository runtimeRepository;
  final ProjectsStore store;
  final ServerStatusController statusController;
  final ServerProcessController processController;

  const ProjectsController(
    this.repository,
    this.runtimeRepository, {
    required this.store,
    required this.statusController,
    required this.processController,
  });

  Future<void> init() async {
    statusController.connect();
    processController.connect();

    if (store.state is ProjectsStoreInitialState) {
      await load();
    }
  }

  void dispose() {
    statusController.disconnect();
    processController.disconnect();
  }

  Future<void> load() async {
    if (store.state is! ProjectsStoreSuccessState) {
      store.state = ProjectsStoreState.loading();
    }

    final result = await repository.getProjects();

    if (result.isFailure) {
      store.state = ProjectsStoreState.failure(result.failure);
      result.failure.throwError();
    }

    final projects = result.success;

    store.state = projects.isEmpty
        ? ProjectsStoreState.empty()
        : ProjectsStoreState.success(projects);
  }

  Future<void> delete(String projectId) async {
    final result = await repository.deleteProject(projectId);

    if (result.isFailure) {
      store.state = ProjectsStoreState.failure(result.failure);
      result.failure.throwError();
    }

    await load();
  }

  Future<String?> create({required String fileTypeLabel}) async {
    final pickResult = await runtimeRepository.pickFile(
      label: fileTypeLabel,
      extensions: _audioExtensions,
    );

    if (pickResult.isFailure) {
      store.state = ProjectsStoreState.failure(pickResult.failure);
      pickResult.failure.throwError();
    }

    final file = pickResult.success;

    if (file == null) {
      return null;
    }

    store.state = ProjectsStoreState.creating(file.name);
    final result = await repository.createProject(
      CreateProjectParamsEntity(file: file),
    );

    if (result.isFailure) {
      store.state = ProjectsStoreState.failure(result.failure);
      result.failure.throwError();
    }

    return result.success.id;
  }
}
