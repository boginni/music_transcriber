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
    if (store.state is! LabStoreReadyState) {
      store.state = LabStoreState.loading();
    }
    final (experiments, projects) = await (
      repository.getExperiments(),
      transcriptionRepository.getProjects(),
    ).wait;

    if (experiments.isFailure) {
      store.state = LabStoreState.failure(experiments.failure);
      experiments.failure.throwError();
    }
    if (projects.isFailure) {
      store.state = LabStoreState.failure(projects.failure);
      projects.failure.throwError();
    }

    final state = store.state;
    store.state = state is LabStoreReadyState
        ? state.copyWith(
            experiments: experiments.success,
            projects: projects.success,
          )
        : LabStoreState.ready(
            experiments: experiments.success,
            projects: projects.success,
          );
  }

  Future<void> open(String id) async {
    final state = store.state;
    if (state is LabStoreReadyState && state.open?.id == id) {
      return;
    }
    await _show(await repository.getExperiment(id));
  }

  Future<void> create(CreateLabExperimentParamsEntity params) async {
    await _show(await repository.createExperiment(params));
    await load();
  }

  Future<void> rename(String name) async {
    final open = _ready?.open;
    if (open != null && name.trim().isNotEmpty) {
      await _show(await repository.renameExperiment(open.id, name));
      await load();
    }
  }

  Future<void> deleteOpen() async {
    final open = _ready?.open;
    if (open == null) {
      return;
    }
    final result = await repository.deleteExperiment(open.id);
    _throwIfFailed(result);
    playerController.unload();
    _update((s) => s.copyWith(open: () => null));
    await load();
  }

  Future<void> addCuts(List<String> descriptions, {String? parent}) async {
    final open = _ready?.open;
    final clean = [
      for (final d in descriptions)
        if (d.trim().isNotEmpty) d.trim(),
    ];
    if (open != null && clean.isNotEmpty) {
      await _show(await repository.addCuts(open.id, clean, parent: parent));
      await load();
    }
  }

  Future<void> removeDrums({String? parent}) async {
    final open = _ready?.open;
    if (open != null) {
      await _show(
        await repository.addCuts(
          open.id,
          const [],
          parent: parent,
          op: LabCutOpEnum.removeDrums,
        ),
      );
      await load();
    }
  }

  // A cancelled run keeps what it finished, so the experiment is fetched
  // again whatever the outcome.
  Future<void> run() async {
    final state = _ready;
    final open = state?.open;
    if (state == null ||
        open == null ||
        state.running ||
        open.pending.isEmpty) {
      return;
    }
    playerController.pause();
    store.state = state.copyWith(running: true, failure: () => null);

    final result = await repository.run(open.id);

    final cancelled = _ready?.cancelling ?? false;
    _update((s) => s.copyWith(running: false, cancelling: false));
    if (result.isSuccess) {
      await _setOpen(result.success);
    } else {
      final again = await repository.getExperiment(open.id);
      if (again.isSuccess) {
        await _setOpen(again.success);
      }
    }
    await load();
    if (result.isFailure && !cancelled) {
      _update((s) => s.copyWith(failure: () => result.failure));
      if (result.failure is! ServerBusyFailure) {
        result.failure.throwError();
      }
    }
  }

  // Cancels the GPU task that kept this run from starting.
  Future<void> cancelRunning() async {
    if (_ready?.failure is! ServerBusyFailure) {
      return;
    }
    final result = await serverRepository.cancelTask();
    if (result.isFailure) {
      result.failure.throwError();
    }
    _update((s) => s.copyWith(failure: () => null));
  }

  Future<void> cancel() async {
    final state = _ready;
    if (state == null || !state.running || state.cancelling) {
      return;
    }
    store.state = state.copyWith(cancelling: true);

    final result = await serverRepository.cancelTask();

    if (result.isFailure) {
      _update((s) => s.copyWith(cancelling: false));
    }
  }

  void hear(String id) {
    _update((s) => s.copyWith(heard: id));
    playerController.solo(id);
  }

  void hearNext({bool back = false}) {
    final state = _ready;
    if (state == null || state.open == null) {
      return;
    }
    final ids = state.audibleIds;
    final i = ids.indexOf(state.heard);
    hear(ids[(i + (back ? -1 : 1)) % ids.length]);
  }

  Future<void> rate(LabCutEntity cut, int rating) => _rate(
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
      await _rate(cut, notes: notes);
    }
  }

  Future<void> deleteCut(LabCutEntity cut) async {
    final open = _ready?.open;
    if (open != null) {
      await _show(await repository.deleteCut(open.id, cut.id));
      await load();
    }
  }

  Future<void> _rate(LabCutEntity cut, {int? rating, String? notes}) async {
    final open = _ready?.open;
    if (open == null) {
      return;
    }
    final result = await repository.rateCut(
      open.id,
      cut.id,
      rating: rating,
      notes: notes,
    );
    _throwIfFailed(result);
    _update((s) => s.copyWith(open: () => result.success));
    unawaited(load());
  }

  Future<void> _show(Result<LabExperimentEntity> result) async {
    _throwIfFailed(result);
    _update((s) => s.copyWith(failure: () => null));
    await _setOpen(result.success);
  }

  Future<void> _setOpen(LabExperimentEntity experiment) async {
    final state = _ready;
    if (state == null) {
      return;
    }
    final ids = {
      LabStoreReadyState.clipId,
      for (final c in experiment.cuts)
        if (c.url != null) c.id,
    };
    final heard = state.open?.id != experiment.id || !ids.contains(state.heard)
        ? LabStoreReadyState.clipId
        : state.heard;
    store.state = state.copyWith(open: () => experiment, heard: heard);
    await playerController.loadRecordings({
      LabStoreReadyState.clipId: experiment.clipUrl,
      for (final c in experiment.cuts) c.id: ?c.url,
    }, audible: heard);
  }

  void _throwIfFailed(Result<Object?> result) {
    if (result.isFailure) {
      _update((s) => s.copyWith(failure: () => result.failure));
      result.failure.throwError();
    }
  }

  LabStoreReadyState? get _ready => switch (store.state) {
    final LabStoreReadyState state => state,
    _ => null,
  };

  void _update(LabStoreReadyState Function(LabStoreReadyState state) change) {
    if (_ready case final state?) {
      store.state = change(state);
    }
  }
}
