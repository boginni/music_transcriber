import '../../../domain/dto/entities/transcription/model_size.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../../domain/repositories/server_repository.dart';
import '../../../domain/repositories/transcription_repository.dart';
import '../../server_status/controllers/server_status_controller.dart';
import 'analysis_store.dart';

class AnalysisController {
  final TranscriptionRepository repository;
  final ServerRepository serverRepository;
  final AnalysisStore store;
  final ServerStatusController statusController;
  final String? projectId;
  final ClipEntity? range;

  const AnalysisController(
    this.repository,
    this.serverRepository, {
    required this.store,
    required this.statusController,
    required this.projectId,
    required this.range,
  });

  Future<void> init() async {
    statusController.connect();
    await load();
  }

  void dispose() => statusController.disconnect();

  Future<void> load() async {
    final projectId = this.projectId;
    final range = this.range;
    if (projectId == null || range == null) {
      store.state = AnalysisStoreState.invalidParams();
      return;
    }
    final previous = store.state;

    final result = await repository.getProject(projectId);

    if (result.isFailure) {
      store.state = AnalysisStoreState.failure(result.failure);
      result.failure.throwError();
    }

    store.state = AnalysisStoreState.setup(
      project: result.success,
      range: range,
      detector: switch (previous) {
        AnalysisStoreSetupState(:final detector) => detector,
        _ => ModelSize.large,
      },
    );
  }

  void setDetector(ModelSize detector) {
    final state = store.state;
    if (state is AnalysisStoreSetupState) {
      store.state = AnalysisStoreState.setup(
        project: state.project,
        range: state.range,
        detector: detector,
      );
    }
  }

  Future<String?> analyze() async {
    final setup = store.state;
    if (setup is! AnalysisStoreSetupState) {
      return null;
    }
    store.state = AnalysisStoreState.detecting(setup);

    final clip = await repository.addClip(
      AddClipParamsEntity(projectId: setup.project.id, clip: setup.range),
    );

    if (clip.isFailure) {
      store.state = AnalysisStoreState.failure(clip.failure);
      clip.failure.throwError();
    }

    final result = await repository.analyzeClip(
      AnalyzeClipParamsEntity(
        projectId: setup.project.id,
        clipId: clip.success.id,
        detector: setup.detector,
      ),
    );

    final cancelled = switch (store.state) {
      AnalysisStoreDetectingState(:final cancelling) => cancelling,
      _ => false,
    };
    if (result.isFailure && cancelled) {
      store.state = setup;
      return null;
    }

    if (result.isFailure) {
      store.state = AnalysisStoreState.failure(result.failure);
      result.failure.throwError();
    }

    store.state = setup;
    return result.success.id;
  }

  Future<void> cancel() async {
    final state = store.state;
    if (state is! AnalysisStoreDetectingState || state.cancelling) {
      return;
    }
    store.state = AnalysisStoreState.detecting(state.setup, cancelling: true);

    final result = await serverRepository.cancelTask();

    final current = store.state;
    if (result.isFailure && current is AnalysisStoreDetectingState) {
      store.state = AnalysisStoreState.detecting(current.setup);
    }
  }
}
