import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/lab/lab_entity.dart';
import '../../../domain/repositories/lab_repository.dart';
import '../../../domain/repositories/transcription_repository.dart';
import '../../transcribe/controllers/player_controller.dart';
import '../../transcribe/controllers/server_status_controller.dart';
import 'lab_store.dart';

/// The SAM description lab (docs/sam-description-lab.md): experiments of
/// descriptions on a clip, listened to side by side and rated.
class LabController {
  LabController(
    this.repository,
    this.transcription, {
    required this.store,
    required this.playerController,
    required this.statusController,
  });

  final LabRepository repository;

  /// For the projects to clip, and cancelling a run.
  final TranscriptionRepository transcription;
  final LabStore store;
  final PlayerController playerController;
  final ServerStatusController statusController;

  Future<void> init() async {
    statusController.connect();
    await Future.wait([loadExperiments(), _loadProjects()]);
  }

  void dispose() {
    playerController.dispose();
    statusController.dispose();
  }

  Future<void> loadExperiments() async {
    final result = await repository.getExperiments();
    if (result.isFailure) {
      store
        ..experiments = const []
        ..failure = result.failure;
      return;
    }
    store.experiments = result.success;
  }

  Future<void> _loadProjects() async {
    final result = await transcription.getProjects();
    if (result.isSuccess) {
      store.projects = result.success;
    }
  }

  /// Shows [result]'s experiment (and loads its audio), or its failure.
  Future<bool> _show(Result<LabExperimentEntity> result) async {
    if (result.isFailure) {
      store.failure = result.failure;
      return false;
    }
    store.failure = null;
    await _setOpen(result.success);
    return true;
  }

  Future<void> _setOpen(LabExperimentEntity experiment) async {
    final before = store.open;
    store.open = experiment;
    final ids = {
      LabStore.clipId,
      for (final c in experiment.cuts)
        if (c.url != null) c.id,
    };
    if (before?.id != experiment.id || !ids.contains(store.heard)) {
      store.heard = LabStore.clipId;
    }
    await playerController.loadRecordings({
      LabStore.clipId: experiment.clipUrl,
      for (final c in experiment.cuts) c.id: ?c.url,
    }, audible: store.heard);
  }

  Future<void> open(String id) async {
    if (store.open?.id == id) {
      return;
    }
    await _show(await repository.getExperiment(id));
  }

  /// A new experiment, opened (not run: [run] extracts).
  Future<bool> create(CreateLabExperimentParamsEntity params) async {
    final ok = await _show(await repository.createExperiment(params));
    if (ok) {
      await loadExperiments();
    }
    return ok;
  }

  Future<void> rename(String name) async {
    final open = store.open;
    if (open != null && name.trim().isNotEmpty) {
      await _show(await repository.renameExperiment(open.id, name));
      await loadExperiments();
    }
  }

  Future<void> deleteOpen() async {
    final open = store.open;
    if (open == null) {
      return;
    }
    final result = await repository.deleteExperiment(open.id);
    if (result.isFailure) {
      store.failure = result.failure;
      return;
    }
    playerController.unload();
    store.open = null;
    await loadExperiments();
  }

  /// SAM cuts of the clip, or of [parent] (another cut).
  Future<void> addCuts(List<String> descriptions, {String? parent}) async {
    final open = store.open;
    final clean = [
      for (final d in descriptions)
        if (d.trim().isNotEmpty) d.trim(),
    ];
    if (open != null && clean.isNotEmpty) {
      await _show(await repository.addCuts(open.id, clean, parent: parent));
      await loadExperiments();
    }
  }

  /// The clip (or [parent]) without its drums, by Demucs: a source for
  /// more cuts.
  Future<void> removeDrums({String? parent}) async {
    final open = store.open;
    if (open != null) {
      await _show(
        await repository.addCuts(
          open.id,
          const [],
          parent: parent,
          op: LabCutOp.removeDrums,
        ),
      );
      await loadExperiments();
    }
  }

  /// Extracts the descriptions not done yet. Cancelled: what finished is
  /// kept.
  Future<void> run() async {
    final open = store.open;
    if (open == null || store.running || open.pending.isEmpty) {
      return;
    }
    playerController.pause();
    store
      ..running = true
      ..failure = null;
    final result = await repository.run(open.id);
    final cancelled = store.cancelling;
    store
      ..running = false
      ..cancelling = false;
    if (result.isSuccess) {
      await _setOpen(result.success);
    } else {
      // Cancelled (or failed midway): show what was finished.
      if (!cancelled) {
        store.failure = result.failure;
      }
      final again = await repository.getExperiment(open.id);
      if (again.isSuccess) {
        await _setOpen(again.success);
      }
    }
    await loadExperiments();
  }

  Future<void> cancel() async {
    if (!store.running) {
      return;
    }
    store.cancelling = true;
    final result = await transcription.cancelTask();
    if (result.isFailure) {
      store.cancelling = false;
    }
  }

  /// Hear [id] ([LabStore.clipId] or a cut), from the same spot.
  void hear(String id) {
    store.heard = id;
    playerController.solo(id);
  }

  /// The next (or previous) extracted cut, the clip first: quick A/B.
  void hearNext({bool back = false}) {
    final open = store.open;
    if (open == null) {
      return;
    }
    final ids = [
      LabStore.clipId,
      for (final (c, _) in open.tree)
        if (c.url != null) c.id,
    ];
    final i = ids.indexOf(store.heard);
    hear(ids[(i + (back ? -1 : 1)) % ids.length]);
  }

  Future<void> rate(LabCutEntity cut, int rating) => _rate(
    cut,
    rating: rating == cut.rating ? 0 : rating, // the same star again: unrate
  );

  Future<void> note(LabCutEntity cut, String notes) async {
    if (notes != cut.notes) {
      await _rate(cut, notes: notes);
    }
  }

  Future<void> _rate(LabCutEntity cut, {int? rating, String? notes}) async {
    final open = store.open;
    if (open == null) {
      return;
    }
    final result = await repository.rateCut(
      open.id,
      cut.id,
      rating: rating,
      notes: notes,
    );
    if (result.isFailure) {
      store.failure = result.failure;
      return;
    }
    // Same audio: no reload needed.
    store.open = result.success;
    unawaited(loadExperiments());
  }

  Future<void> deleteCut(LabCutEntity cut) async {
    final open = store.open;
    if (open != null) {
      await _show(await repository.deleteCut(open.id, cut.id));
      await loadExperiments();
    }
  }
}
