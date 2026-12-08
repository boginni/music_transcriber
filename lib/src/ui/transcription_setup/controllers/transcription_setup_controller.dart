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
    if (projectId == null || range == null || separation == null) {
      store.state = TranscriptionSetupStoreState.invalidParams();
      return;
    }
    store.state = TranscriptionSetupStoreState.loading();

    final project = await repository.getProject(projectId);

    if (project.isFailure) {
      store.state = TranscriptionSetupStoreState.failure(project.failure);
      project.failure.throwError();
    }

    final names = await _names(project.success);

    if (names.isFailure) {
      store.state = TranscriptionSetupStoreState.failure(names.failure);
      names.failure.throwError();
    }

    store.state = TranscriptionSetupStoreState.setup(
      project: project.success,
      range: range,
      separation: separation,
      analysisId: analysisId,
      ownParts: [
        for (final p in ownParts)
          if (instrumentIds.contains(p.id)) p,
      ],
      instruments: [
        for (final id in instrumentIds)
          DetectedInstrumentEntity(
            id: id,
            name:
                {
                  ...names.success,
                  for (final p in ownParts) p.id: p.name,
                }[id] ??
                id,
            share: 0,
          ),
      ],
    );
  }

  Future<Result<Map<String, String>>> _names(ProjectEntity project) async {
    if (instrumentIds.isEmpty) {
      return const Result.success({});
    }
    if (analysisId case final analysisId?) {
      final analysis = await repository.getAnalysis(project.id, analysisId);
      if (analysis.isFailure) {
        return Result.failure(analysis.failure);
      }
      return Result.success({
        for (final i in analysis.success.instruments) i.id: i.name,
      });
    }
    final hints = await repository.getInstrumentHints();
    if (hints.isFailure) {
      return Result.failure(hints.failure);
    }
    return Result.success({for (final h in hints.success) h.id: h.name});
  }

  void setTranscriber(
    TranscriptionEngineEnum engine,
    MuscriptorSizeEnum? size,
  ) {
    _update((s) => s.copyWith(engine: engine, muscriptor: size));
  }

  void setFast(bool fast) => _update((s) => s.copyWith(fast: fast));

  void setIsolator(ModelSizeEnum isolator) {
    _update((s) => s.copyWith(isolator: isolator));
  }

  void setDefaultLabels(LabelModeEnum mode) {
    _update(
      (s) => s.copyWith(
        defaultLabels: mode,
        labels: {...s.labels}..removeWhere((_, m) => m == mode),
      ),
    );
  }

  void setLabels(String instrumentId, LabelModeEnum? mode) {
    _update(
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

    final clip = await repository.addClip(
      AddClipParamsEntity(projectId: setup.project.id, clip: setup.range),
    );

    if (clip.isFailure) {
      store.state = TranscriptionSetupStoreState.failure(clip.failure);
      clip.failure.throwError();
    }

    final result = await repository.transcribeClip(
      TranscribeClipParamsEntity(
        projectId: setup.project.id,
        clipId: clip.success.id,
        options: setup.options,
        analysisId: setup.analysisId,
      ),
    );

    final cancelled = switch (store.state) {
      TranscriptionSetupStoreTranscribingState(:final cancelling) => cancelling,
      _ => false,
    };
    if (result.isFailure && cancelled) {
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

    final current = store.state;
    if (result.isFailure &&
        current is TranscriptionSetupStoreTranscribingState) {
      store.state = TranscriptionSetupStoreState.transcribing(current.setup);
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

  void _update(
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
