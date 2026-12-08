import 'package:music_synth/music_synth.dart';
import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:sheet_music/sheet_music.dart';

import '../../../domain/dto/entities/transcription/history_entity.dart';
import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../../domain/failures/server_busy_failure.dart';
import '../../../domain/repositories/device_runtime_repository.dart';
import '../../../domain/repositories/transcription_repository.dart';
import '../../player/controllers/player_controller.dart';
import '../../server_status/controllers/server_status_controller.dart';
import 'note_naming_enum.dart';
import 'sheet_panel_enum.dart';
import 'sheet_store.dart';
import 'sheet_view_store.dart';
import 'sheet_width_enum.dart';

class SheetController {
  final TranscriptionRepository repository;
  final DeviceRuntimeRepository runtimeRepository;
  final SheetStore store;
  final SheetViewStore viewStore;
  final PlayerController playerController;
  final ServerStatusController statusController;
  final ScoreViewController scoreController;
  final String? jobId;

  const SheetController(
    this.repository,
    this.runtimeRepository, {
    required this.store,
    required this.viewStore,
    required this.playerController,
    required this.statusController,
    required this.scoreController,
    required this.jobId,
  });

  // The note names come in the app's language, from the page.
  Future<void> init({
    List<String>? letterNames,
    List<String>? solfegeNames,
  }) async {
    _updateView(
      (s) => s.copyWith(letterNames: letterNames, solfegeNames: solfegeNames),
    );
    statusController.connect();
    await load();
  }

  void dispose() {
    playerController.dispose();
    statusController.disconnect();
    store.dispose();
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

  static const minBpm = 20;
  static const maxBpm = 300;

  // Plays the parts at `bpm`, within minBpm..maxBpm.
  Future<void> setTempo(int bpm) async {
    final timing = _timing;
    if (timing == null) {
      return;
    }
    await playerController.setSpeed(
      timing.speedFor(bpm.clamp(minBpm, maxBpm)),
    );
  }

  // A tempo as typed; anything but a whole number is ignored.
  Future<void> setTypedTempo(String typed) async {
    if (int.tryParse(typed.trim()) case final bpm?) {
      await setTempo(bpm);
    }
  }

  Future<void> nudgeTempo(int by) async {
    final timing = _timing;
    if (timing != null) {
      await setTempo(timing.bpmAt(playerController.store.state.speed) + by);
    }
  }

  Future<void> resetTempo() => playerController.setSpeed(1);

  TimingEntity? get _timing => switch (store.state) {
    SheetStoreReadyState(:final sheet) => sheet.timing,
    SheetStoreBusyState(:final ready) => ready.sheet.timing,
    _ => null,
  };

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

  Future<void> setSource(String trackId, TrackSourceEnum source) async {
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

  void setPanel(SheetPanelEnum? panel) => _updateView(
    (s) => s.copyWith(panel: () => panel == s.panel ? null : panel),
  );

  void setNoteNames(bool on) => _updateView((s) => s.copyWith(noteNames: on));

  void setNaming(NoteNamingEnum naming) =>
      _updateView((s) => s.copyWith(naming: naming));

  void setFollow(bool on) => _updateView((s) => s.copyWith(follow: on));

  void setHorizontal(bool on) => _updateView((s) => s.copyWith(horizontal: on));

  void setWidth(SheetWidthEnum width) =>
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
    store.state = SheetStoreState.ready(
      sheet,
      steps: steps,
      selection: {for (final p in sheet.includedParts) p.id},
      simplify: sheet.simplify,
    );
    scoreController.load(
      sheet.score,
      sheet.timing,
      options: _scoreOptions(viewStore.state),
    );
    final loading = playerController.loadSheet(sheet, position: position);
    _syncMuted();
    await loading;
  }

  void _syncMuted() {
    final muted = {
      for (final t in playerController.store.state.tracks)
        if (t.source == TrackSourceEnum.off && t.hasSynth) t.id,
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
    scoreController.setOptions(_scoreOptions(viewStore.state));
  }

  static ScoreViewOptionsEntity _scoreOptions(SheetViewStoreState view) =>
      ScoreViewOptionsEntity(
        hiddenParts: view.hiddenOnSheet,
        noteNames: view.shownNoteNames,
        staffSpace: view.staffSpace,
        horizontal: view.horizontal,
        follow: view.follow,
      );
}
