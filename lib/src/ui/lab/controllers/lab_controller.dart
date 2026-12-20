import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/lab/lab_cut_op_enum.dart';
import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/params/lab/create_lab_experiment_params_entity.dart';
import '../../../domain/failures/server_busy_failure.dart';
import '../../../domain/repositories/lab_repository.dart';
import '../../../domain/repositories/server_repository.dart';
import '../../../domain/repositories/transcription_repository.dart';
import '../../player/controllers/player_controller.dart';
import '../../server_status/controllers/server_status_controller.dart';
import 'lab_store.dart';

class LabController {
  final LabRepository repository;
  final TranscriptionRepository transcriptionRepository;
  final ServerRepository serverRepository;
  final LabStore store;
  final PlayerController playerController;
  final ServerStatusController statusController;
  final String? experimentId;

  const LabController(
    this.repository,
    this.transcriptionRepository,
    this.serverRepository, {
    required this.store,
    required this.playerController,
    required this.statusController,
    required this.experimentId,
  });

  Future<void> init() async {
    statusController.connect();
    await load();

    if (experimentId case final id?) {
      await open(id);
    }
  }

  void dispose() {
    playerController.dispose();
    statusController.disconnect();
    store.dispose();
  }

  void startNewExperiment(List<ProjectSummaryEntity> projects) =>
      store.newExperiment.reset(projects);

  void startAddingDescriptions() => store.addDescriptions.clear();

  Future<void> load() async {
    if (store.state is! LabStoreSuccessState) {
      store.state = LabStoreState.loading();
    }

    final experimentsLoading = repository.getExperiments();
    final projectsLoading = transcriptionRepository.getProjects();
    final experimentsResult = await experimentsLoading;
    final projectsResult = await projectsLoading;

    if (experimentsResult.isFailure) {
      store.state = LabStoreState.failure(experimentsResult.failure);
      experimentsResult.failure.throwError();
    }

    if (projectsResult.isFailure) {
      store.state = LabStoreState.failure(projectsResult.failure);
      projectsResult.failure.throwError();
    }

    final state = store.state;

    store.state = state is LabStoreSuccessState
        ? state.copyWith(
            experiments: experimentsResult.success,
            projects: projectsResult.success,
          )
        : LabStoreState.success(
            experiments: experimentsResult.success,
            projects: projectsResult.success,
          );
  }

  Future<void> open(String id) async {
    final state = store.state;

    if (state is LabStoreSuccessState && state.openExperiment?.id == id) {
      return;
    }

    await _showExperiment(await repository.getExperiment(id));
  }

  Future<void> create(CreateLabExperimentParamsEntity params) async {
    await _showExperiment(await repository.createExperiment(params));
    await load();
  }

  Future<void> rename(String name) async {
    final openExperiment = _ready?.openExperiment;

    final hasName = name.trim().isNotEmpty;

    if (openExperiment != null && hasName) {
      await _showExperiment(
        await repository.renameExperiment(openExperiment.id, name),
      );
      await load();
    }
  }

  Future<void> deleteOpen() async {
    final openExperiment = _ready?.openExperiment;

    if (openExperiment == null) {
      return;
    }

    final result = await repository.deleteExperiment(openExperiment.id);

    _throwIfFailed(result);
    playerController.unload();
    _updateState((s) => s.copyWith(openExperiment: () => null));
    await load();
  }

  Future<void> addCuts(List<String> descriptions, {String? parent}) async {
    final openExperiment = _ready?.openExperiment;
    final clean = descriptions
        .map((description) => description.trim())
        .where((description) => description.isNotEmpty)
        .toList();

    if (openExperiment != null && clean.isNotEmpty) {
      await _showExperiment(
        await repository.addCuts(openExperiment.id, clean, parent: parent),
      );
      await load();
    }
  }

  Future<void> removeDrums({String? parent}) async {
    final openExperiment = _ready?.openExperiment;

    if (openExperiment != null) {
      await _showExperiment(
        await repository.addCuts(
          openExperiment.id,
          const [],
          parent: parent,
          op: LabCutOpEnum.removeDrums,
        ),
      );
      await load();
    }
  }

  /// Runs the [LabExperimentEntity]'s pending cuts, then fetches it again.
  ///
  /// QUIRK: a cancelled run keeps what it finished, so it is fetched whatever the
  /// outcome.
  Future<void> run() async {
    final state = _ready;
    final openExperiment = state?.openExperiment;

    if (state == null || openExperiment == null) {
      return;
    }

    final isRunnable =
        state.running == false && openExperiment.pending.isNotEmpty;

    if (isRunnable == false) {
      return;
    }

    playerController.pause();
    store.state = state.copyWith(running: true, failure: () => null);

    final result = await repository.run(openExperiment.id);

    final wasCancelled = _ready?.cancelling ?? false;

    _updateState((s) => s.copyWith(running: false, cancelling: false));

    if (result.isSuccess) {
      await _setOpen(result.success);
    } else {
      final refreshedResult = await repository.getExperiment(openExperiment.id);

      if (refreshedResult.isSuccess) {
        await _setOpen(refreshedResult.success);
      }
    }

    await load();

    if (result.isFailure && wasCancelled == false) {
      _updateState((s) => s.copyWith(failure: () => result.failure));

      if (result.failure is! ServerBusyFailure) {
        result.failure.throwError();
      }
    }
  }

  /// Cancels the GPU task that kept this [run] from starting.
  Future<void> cancelRunning() async {
    if (_ready?.failure is! ServerBusyFailure) {
      return;
    }

    final result = await serverRepository.cancelTask();

    if (result.isFailure) {
      result.failure.throwError();
    }

    _updateState((s) => s.copyWith(failure: () => null));
  }

  Future<void> cancel() async {
    final state = _ready;

    if (state == null) {
      return;
    }

    final canCancel = state.running && state.cancelling == false;

    if (canCancel == false) {
      return;
    }

    store.state = state.copyWith(cancelling: true);

    final result = await serverRepository.cancelTask();

    if (result.isFailure) {
      _updateState((s) => s.copyWith(cancelling: false));
    }
  }

  void hear(String id) {
    _updateState((s) => s.copyWith(heardId: id));
    playerController.solo(id);
  }

  void hearNext({bool isBackwards = false}) {
    final state = _ready;

    if (state == null || state.openExperiment == null) {
      return;
    }

    final ids = state.audibleIds;
    final i = ids.indexOf(state.heardId);

    hear(ids[(i + (isBackwards ? -1 : 1)) % ids.length]);
  }

  Future<void> rate(LabCutEntity cut, int rating) => _rateCut(
    cut,
    rating: rating == cut.rating ? 0 : rating,
  );

  Future<void> rateHeard(int rating) async {
    if (_ready?.heardCut case final cut?) {
      await rate(cut, rating);
    }
  }

  Future<void> note(LabCutEntity cut, String notes) async {
    if (notes != cut.notes) {
      await _rateCut(cut, notes: notes);
    }
  }

  Future<void> deleteCut(LabCutEntity cut) async {
    final openExperiment = _ready?.openExperiment;

    if (openExperiment != null) {
      await _showExperiment(
        await repository.deleteCut(openExperiment.id, cut.id),
      );
      await load();
    }
  }

  Future<void> _rateCut(LabCutEntity cut, {int? rating, String? notes}) async {
    final openExperiment = _ready?.openExperiment;

    if (openExperiment == null) {
      return;
    }

    final result = await repository.rateCut(
      openExperiment.id,
      cut.id,
      rating: rating,
      notes: notes,
    );

    _throwIfFailed(result);
    _updateState((s) => s.copyWith(openExperiment: () => result.success));
    unawaited(load());
  }

  Future<void> _showExperiment(Result<LabExperimentEntity> result) async {
    _throwIfFailed(result);
    _updateState((s) => s.copyWith(failure: () => null));
    await _setOpen(result.success);
  }

  Future<void> _setOpen(LabExperimentEntity experiment) async {
    final state = _ready;

    if (state == null) {
      return;
    }

    final audibleCuts = experiment.cuts.where((cut) => cut.url != null);
    final ids = {
      LabStoreSuccessState.clipId,
      for (final cut in audibleCuts) cut.id,
    };

    final isSameExperiment = state.openExperiment?.id == experiment.id;
    final isHeardCutKept = isSameExperiment && ids.contains(state.heardId);
    final heardId = isHeardCutKept
        ? state.heardId
        : LabStoreSuccessState.clipId;

    store.state = state.copyWith(
      openExperiment: () => experiment,
      heardId: heardId,
    );
    await playerController.loadRecordings({
      LabStoreSuccessState.clipId: experiment.clipUrl,
      for (final cut in experiment.cuts) cut.id: ?cut.url,
    }, audible: heardId);
  }

  void _throwIfFailed(Result<Object?> result) {
    if (result.isFailure) {
      _updateState((s) => s.copyWith(failure: () => result.failure));
      result.failure.throwError();
    }
  }

  LabStoreSuccessState? get _ready => switch (store.state) {
    final LabStoreSuccessState state => state,
    _ => null,
  };

  void _updateState(
    LabStoreSuccessState Function(LabStoreSuccessState state) change,
  ) {
    if (_ready case final state?) {
      store.state = change(state);
    }
  }
}
