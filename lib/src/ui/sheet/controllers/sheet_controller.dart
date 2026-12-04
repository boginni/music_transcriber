import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/transcription/history_entity.dart';
import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../../domain/failures/server_busy_failure.dart';
import '../../../domain/repositories/device_runtime_repository.dart';
import '../../../domain/repositories/transcription_repository.dart';
import '../../player/controllers/mix_track.dart';
import '../../player/controllers/player_controller.dart';
import '../../server_status/controllers/server_status_controller.dart';
import 'sheet_store.dart';
import 'sheet_view_store.dart';

class SheetController {
  final TranscriptionRepository repository;
  final DeviceRuntimeRepository runtimeRepository;
  final SheetStore store;
  final SheetViewStore viewStore;
  final PlayerController playerController;
  final ServerStatusController statusController;
  final String? jobId;

  const SheetController(
    this.repository,
    this.runtimeRepository, {
    required this.store,
    required this.viewStore,
    required this.playerController,
    required this.statusController,
    required this.jobId,
  });

  Future<void> init() async {
    statusController.connect();
    await load();
  }

  void dispose() {
    playerController.dispose();
    statusController.disconnect();
  }

  Future<void> load() async {
    final jobId = this.jobId;
    if (jobId == null) {
      store.state = SheetStoreState.invalidParams();
      return;
    }
    store.state = SheetStoreState.loading();

    final (sheet, steps) = await (
      repository.openJob(jobId),
      repository.getSteps(),
    ).wait;

    if (sheet.isFailure) {
      store.state = SheetStoreState.failure(sheet.failure);
      sheet.failure.throwError();
    }

    await _show(sheet.success, steps: steps.isSuccess ? steps.success : []);
    if (steps.isFailure) {
      steps.failure.throwError();
    }
  }

  void setPart(String partId, {required bool selected}) {
    _updateReady(
      (s) => s.copyWith(
        selection: selected
            ? {...s.selection, partId}
            : ({...s.selection}..remove(partId)),
      ),
    );
  }

  void setSimplify(bool simplify) {
    _updateReady((s) => s.copyWith(simplify: simplify));
  }

  Future<void> rescore() async {
    final state = store.state;
    if (state is! SheetStoreReadyState || !state.canRescore) {
      return;
    }
    await _edit(
      state,
      () => repository.rescore(
        RescoreParamsEntity(
          jobId: state.sheet.id,
          partIds: state.orderedSelection,
          simplify: state.simplify,
        ),
      ),
    );
  }

  Future<void> runStep(String stepId, {double? value}) async {
    final state = store.state;
    if (state is SheetStoreReadyState) {
      await _edit(
        state,
        () => repository.runStep(state.sheet.id, stepId, value: value),
      );
    }
  }

  Future<void> restoreVersion(int versionId) async {
    final state = store.state;
    if (state is SheetStoreReadyState &&
        state.sheet.history?.current != versionId) {
      await _edit(
        state,
        () => repository.restoreVersion(state.sheet.id, versionId),
      );
    }
  }

  Future<void> transcribeDrums() async {
    final state = switch (store.state) {
      final SheetStoreReadyState ready => ready,
      SheetStoreBusyState(:final ready) => ready,
      _ => null,
    };
    if (state != null) {
      await _edit(state, () => repository.transcribeDrums(state.sheet.id));
    }
  }

  Future<void> cancelRunning() async {
    final state = store.state;
    if (state is! SheetStoreBusyState || state.cancelling) {
      return;
    }
    store.state = SheetStoreState.busy(
      state.ready,
      task: state.task,
      cancelling: true,
    );
    try {
      await statusController.cancelTask();
    } finally {
      if (store.state case SheetStoreBusyState(:final ready, :final task)) {
        store.state = SheetStoreState.busy(ready, task: task);
      }
    }
  }

  void backToSheet() {
    if (store.state case SheetStoreBusyState(:final ready)) {
      store.state = ready;
    }
  }

  void skipBars(int by) {
    final state = switch (store.state) {
      final SheetStoreReadyState ready => ready,
      _ => null,
    };
    if (state == null) {
      return;
    }
    final at = playerController.store.state.position.inMicroseconds / 1e6;
    final to = state.sheet.timing.barStartFrom(at, by);
    playerController.seek(
      Duration(microseconds: (to.clamp(0, double.infinity) * 1e6).round()),
    );
  }

  Future<void> undo() async {
    final state = store.state;
    if (state is! SheetStoreReadyState) {
      return;
    }
    if (state.sheet.history?.parentOfCurrent case final parent?) {
      await restoreVersion(parent);
    }
  }

  Future<void> setInstrument(String partId, int program) async {
    final state = store.state;
    if (state is! SheetStoreReadyState) {
      return;
    }
    final saved = repository.setInstrument(
      SetInstrumentParamsEntity(
        jobId: state.sheet.id,
        partId: partId,
        program: program,
      ),
    );
    await playerController.setProgram(partId, program);
    final result = await saved;
    if (result.isFailure) {
      result.failure.throwError();
    }
  }

  Future<void> setSource(String trackId, TrackSource source) async {
    final change = playerController.setSource(trackId, source);
    _syncMuted();
    await change;
  }

  Future<void> listenExternally(String url) async {
    final result = await runtimeRepository.openExternally(url);
    if (result.isFailure) {
      result.failure.throwError();
    }
  }

  void setPanel(SheetPanel? panel) => _updateView(
    (s) => s.copyWith(panel: () => panel == s.panel ? null : panel),
  );

  void setNoteNames(bool on) => _updateView((s) => s.copyWith(noteNames: on));

  void setNaming(NoteNaming naming) =>
      _updateView((s) => s.copyWith(naming: naming));

  void setFollow(bool on) => _updateView((s) => s.copyWith(follow: on));

  void setHorizontal(bool on) => _updateView((s) => s.copyWith(horizontal: on));

  void setWidth(SheetWidth width) =>
      _updateView((s) => s.copyWith(width: width));

  void zoomIn() => _updateView((s) => s.copyWith(zoomIndex: s.zoomIndex + 1));

  void zoomOut() => _updateView((s) => s.copyWith(zoomIndex: s.zoomIndex - 1));

  void resetZoom() => _updateView(
    (s) => s.copyWith(zoomIndex: SheetViewStoreState.defaultZoomIndex),
  );

  void setHideMuted(bool on) => _updateView((s) => s.copyWith(hideMuted: on));

  void setHideDisabled(bool on) =>
      _updateView((s) => s.copyWith(hideDisabled: on));

  void setShown(String partId, {required bool shown}) => _updateView(
    (s) => s.copyWith(
      hiddenParts: shown
          ? ({...s.hiddenParts}..remove(partId))
          : {...s.hiddenParts, partId},
    ),
  );

  Future<void> _edit(
    SheetStoreReadyState state,
    Future<Result<SheetEntity>> Function() run,
  ) async {
    final position = playerController.store.state.position;
    playerController.pause();
    store.state = SheetStoreState.loading();

    final result = await run();

    if (result.isFailure) {
      if (result.failure case final ServerBusyFailure busy) {
        store.state = SheetStoreState.busy(state, task: busy.task);
        return;
      }
      store.state = SheetStoreState.failure(result.failure);
      result.failure.throwError();
    }

    await _show(result.success, steps: state.steps, position: position);
  }

  Future<void> _show(
    SheetEntity sheet, {
    required List<StepEntity> steps,
    Duration? position,
  }) async {
    store.state = SheetStoreState.ready(sheet, steps: steps);
    final loading = playerController.loadSheet(sheet, position: position);
    _syncMuted();
    await loading;
  }

  void _syncMuted() {
    final muted = {
      for (final t in playerController.store.state.tracks)
        if (t.source == TrackSource.off && t.hasSynth) t.id,
    };
    _updateView((s) => s.copyWith(mutedParts: muted));
  }

  void _updateReady(
    SheetStoreReadyState Function(SheetStoreReadyState state) change,
  ) {
    final state = store.state;
    if (state is SheetStoreReadyState) {
      store.state = change(state);
    }
  }

  void _updateView(
    SheetViewStoreState Function(SheetViewStoreState state) change,
  ) {
    viewStore.state = change(viewStore.state);
  }
}
