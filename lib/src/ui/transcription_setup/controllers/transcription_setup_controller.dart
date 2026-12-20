import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/transcription/detected_instrument_entity.dart';
import '../../../domain/dto/entities/transcription/label_mode_enum.dart';
import '../../../domain/dto/entities/transcription/model_size_enum.dart';
import '../../../domain/dto/entities/transcription/muscriptor_size_enum.dart';
import '../../../domain/dto/entities/transcription/part_request_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/entities/transcription/separation_mode_enum.dart';
import '../../../domain/dto/entities/transcription/transcription_engine_enum.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../../domain/failures/route_failures.dart';
import '../../../domain/failures/server_busy_failure.dart';
import '../../../domain/repositories/server_repository.dart';
import '../../../domain/repositories/transcription_repository.dart';
import '../../server_status/controllers/server_status_controller.dart';
import 'transcription_setup_store.dart';

class TranscriptionSetupController {
  final TranscriptionRepository repository;
  final ServerRepository serverRepository;
  final TranscriptionSetupStore store;
  final ServerStatusController statusController;
  final String? projectId;
  final ClipEntity? range;
  final SeparationModeEnum? separation;
  final List<String> instrumentIds;
  final List<PartRequestEntity> ownParts;
  final String? analysisId;

  const TranscriptionSetupController(
    this.repository,
    this.serverRepository, {
    required this.store,
    required this.statusController,
    required this.projectId,
    required this.range,
    required this.separation,
    required this.instrumentIds,
    required this.ownParts,
    required this.analysisId,
  });

  Future<void> init() async {
    statusController.connect();
    await load();
  }

  void dispose() => statusController.disconnect();

  Future<void> load() async {
    final projectId = this.projectId;
    final range = this.range;
    final separation = this.separation;

    final isMissingParams =
        projectId == null || range == null || separation == null;

    if (isMissingParams) {
      store.state = TranscriptionSetupStoreState.failure(
        const InvalidRouteParamsFailure(),
      );
      return;
    }

    store.state = TranscriptionSetupStoreState.loading();

    final projectResult = await repository.getProject(projectId);

    if (projectResult.isFailure) {
      store.state = TranscriptionSetupStoreState.failure(projectResult.failure);
      projectResult.failure.throwError();
    }

    final namesResult = await _loadNames(projectResult.success);

    if (namesResult.isFailure) {
      store.state = TranscriptionSetupStoreState.failure(namesResult.failure);
      namesResult.failure.throwError();
    }

    store.state = TranscriptionSetupStoreState.setup(
      project: projectResult.success,
      range: range,
      separation: separation,
      analysisId: analysisId,
      ownParts: ownParts
          .where((part) => instrumentIds.contains(part.id))
          .toList(),
      instruments: [
        for (final id in instrumentIds)
          DetectedInstrumentEntity(
            id: id,
            name:
                {
                  ...namesResult.success,
                  for (final part in ownParts) part.id: part.name,
                }[id] ??
                id,
            share: 0,
          ),
      ],
    );
  }

  Future<Result<Map<String, String>>> _loadNames(ProjectEntity project) async {
    if (instrumentIds.isEmpty) {
      return const Result.success({});
    }

    if (analysisId case final analysisId?) {
      final analysisResult = await repository.getAnalysis(
        project.id,
        analysisId,
      );

      if (analysisResult.isFailure) {
        return Result.failure(analysisResult.failure);
      }

      return Result.success({
        for (final instrument in analysisResult.success.instruments)
          instrument.id: instrument.name,
      });
    }

    final hintsResult = await repository.getInstrumentHints();

    if (hintsResult.isFailure) {
      return Result.failure(hintsResult.failure);
    }

    return Result.success({
      for (final hint in hintsResult.success) hint.id: hint.name,
    });
  }

  void setTranscriber(
    TranscriptionEngineEnum engine,
    MuscriptorSizeEnum? size,
  ) {
    _updateSetup((s) => s.copyWith(engine: engine, muscriptor: size));
  }

  void setFast(bool isFast) => _updateSetup((s) => s.copyWith(fast: isFast));

  void setIsolator(ModelSizeEnum isolator) {
    _updateSetup((s) => s.copyWith(isolator: isolator));
  }

  void setDefaultLabels(LabelModeEnum mode) {
    _updateSetup(
      (s) => s.copyWith(
        defaultLabels: mode,
        labels: {...s.labels}..removeWhere((_, m) => m == mode),
      ),
    );
  }

  void setLabels(String instrumentId, LabelModeEnum? mode) {
    _updateSetup(
      (s) => s.copyWith(
        labels: mode == null || mode == s.defaultLabels
            ? ({...s.labels}..remove(instrumentId))
            : {...s.labels, instrumentId: mode},
      ),
    );
  }

  Future<String?> start() async {
    final setup = switch (store.state) {
      final TranscriptionSetupStoreSetupState setup => setup,
      TranscriptionSetupStoreBusyState(:final setup) => setup,
      _ => null,
    };

    if (setup == null) {
      return null;
    }

    store.state = TranscriptionSetupStoreState.transcribing(setup);

    final clipResult = await repository.addClip(
      AddClipParamsEntity(projectId: setup.project.id, clip: setup.range),
    );

    if (clipResult.isFailure) {
      store.state = TranscriptionSetupStoreState.failure(clipResult.failure);
      clipResult.failure.throwError();
    }

    final result = await repository.transcribeClip(
      TranscribeClipParamsEntity(
        projectId: setup.project.id,
        clipId: clipResult.success.id,
        options: setup.options,
        analysisId: setup.analysisId,
      ),
    );

    final wasCancelled = switch (store.state) {
      TranscriptionSetupStoreTranscribingState(
        cancelling: final isCancelling,
      ) =>
        isCancelling,
      _ => false,
    };

    if (result.isFailure && wasCancelled) {
      store.state = setup;
      return null;
    }

    if (result.isFailure) {
      if (result.failure case final ServerBusyFailure busy) {
        store.state = TranscriptionSetupStoreState.busy(setup, task: busy.task);
        return null;
      }

      store.state = TranscriptionSetupStoreState.failure(result.failure);
      result.failure.throwError();
    }

    return result.success.id;
  }

  Future<void> cancel() async {
    final state = store.state;

    if (state is! TranscriptionSetupStoreTranscribingState ||
        state.cancelling) {
      return;
    }

    store.state = TranscriptionSetupStoreState.transcribing(
      state.setup,
      cancelling: true,
    );

    final result = await serverRepository.cancelTask();

    final currentState = store.state;

    if (result.isFailure &&
        currentState is TranscriptionSetupStoreTranscribingState) {
      store.state = TranscriptionSetupStoreState.transcribing(
        currentState.setup,
      );
    }
  }

  Future<void> cancelRunning() async {
    final state = store.state;

    if (state is! TranscriptionSetupStoreBusyState || state.cancelling) {
      return;
    }

    store.state = TranscriptionSetupStoreState.busy(
      state.setup,
      task: state.task,
      cancelling: true,
    );

    final result = await serverRepository.cancelTask();

    if (result.isFailure) {
      store.state = TranscriptionSetupStoreState.busy(
        state.setup,
        task: state.task,
      );
      result.failure.throwError();
    }
  }

  void backToSetup() {
    if (store.state case TranscriptionSetupStoreBusyState(:final setup)) {
      store.state = setup;
    }
  }

  void _updateSetup(
    TranscriptionSetupStoreSetupState Function(
      TranscriptionSetupStoreSetupState s,
    )
    change,
  ) {
    final state = store.state;

    if (state is TranscriptionSetupStoreSetupState) {
      store.state = change(state);
    }
  }
}
