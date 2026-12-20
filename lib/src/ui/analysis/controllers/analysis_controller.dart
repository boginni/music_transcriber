import '../../../domain/dto/entities/transcription/model_size_enum.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../../domain/failures/route_failures.dart';
import '../../../domain/failures/server_busy_failure.dart';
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
      store.state = AnalysisStoreState.failure(
        const InvalidRouteParamsFailure(),
      );
      return;
    }

    final previousState = store.state;

    if (previousState is! AnalysisStoreSetupState) {
      store.state = AnalysisStoreState.loading();
    }

    final result = await repository.getProject(projectId);

    if (result.isFailure) {
      store.state = AnalysisStoreState.failure(result.failure);
      result.failure.throwError();
    }

    store.state = AnalysisStoreState.setup(
      project: result.success,
      range: range,
      detector: switch (previousState) {
        AnalysisStoreSetupState(:final detector) => detector,
        _ => ModelSizeEnum.large,
      },
    );
  }

  void setDetector(ModelSizeEnum detector) {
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
    final setup = switch (store.state) {
      final AnalysisStoreSetupState setup => setup,
      AnalysisStoreBusyState(:final setup) => setup,
      _ => null,
    };

    if (setup == null) {
      return null;
    }

    store.state = AnalysisStoreState.detecting(setup);

    final clipResult = await repository.addClip(
      AddClipParamsEntity(projectId: setup.project.id, clip: setup.range),
    );

    if (clipResult.isFailure) {
      store.state = AnalysisStoreState.failure(clipResult.failure);
      clipResult.failure.throwError();
    }

    final result = await repository.analyzeClip(
      AnalyzeClipParamsEntity(
        projectId: setup.project.id,
        clipId: clipResult.success.id,
        detector: setup.detector,
      ),
    );

    final wasCancelled = switch (store.state) {
      AnalysisStoreDetectingState(cancelling: final isCancelling) =>
        isCancelling,
      _ => false,
    };

    if (result.isFailure && wasCancelled) {
      store.state = setup;
      return null;
    }

    if (result.isFailure) {
      if (result.failure case final ServerBusyFailure busy) {
        store.state = AnalysisStoreState.busy(setup, task: busy.task);
        return null;
      }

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

    final currentState = store.state;

    if (result.isFailure && currentState is AnalysisStoreDetectingState) {
      store.state = AnalysisStoreState.detecting(currentState.setup);
    }
  }

  Future<void> cancelRunning() async {
    final state = store.state;

    if (state is! AnalysisStoreBusyState || state.cancelling) {
      return;
    }

    store.state = AnalysisStoreState.busy(
      state.setup,
      task: state.task,
      cancelling: true,
    );

    final result = await serverRepository.cancelTask();

    if (result.isFailure) {
      store.state = AnalysisStoreState.busy(state.setup, task: state.task);
      result.failure.throwError();
    }
  }

  void backToSetup() {
    if (store.state case AnalysisStoreBusyState(:final setup)) {
      store.state = setup;
    }
  }
}
