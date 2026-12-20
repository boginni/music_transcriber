import 'package:music_synth/music_synth.dart';
import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';
import 'package:sheet_music/sheet_music.dart';

import '../../../domain/dto/entities/transcription/history_entity.dart';
import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../../domain/failures/route_failures.dart';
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

const minPlaybackBpm = 20;

const maxPlaybackBpm = 300;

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

  /// Loads the sheet, with [letterNames] in the app's language from the page.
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
      store.state = SheetStoreState.failure(const InvalidRouteParamsFailure());
      return;
    }

    store.state = SheetStoreState.loading();

    final sheetLoading = repository.openJob(jobId);
    final stepsLoading = repository.getSteps();
    final sheetResult = await sheetLoading;
    final stepsResult = await stepsLoading;

    if (sheetResult.isFailure) {
      store.state = SheetStoreState.failure(sheetResult.failure);
      sheetResult.failure.throwError();
    }

    await _showSheet(
      sheetResult.success,
      steps: stepsResult.isSuccess ? stepsResult.success : [],
    );

    if (stepsResult.isFailure) {
      stepsResult.failure.throwError();
    }
  }

  void setPart(String partId, {required bool isSelected}) {
    _updateReady(
      (s) => s.copyWith(
        selection: isSelected
            ? {...s.selection, partId}
            : ({...s.selection}..remove(partId)),
      ),
    );
  }

  void setSimplify(bool shouldSimplify) {
    _updateReady((s) => s.copyWith(simplify: shouldSimplify));
  }

  Future<void> rescore() async {
    final state = store.state;

    if (state is! SheetStoreReadyState || state.canRescore == false) {
      return;
    }

    await _editSheet(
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

  Future<void> runStep(String stepId, {double? settingValue}) async {
    final state = store.state;

    if (state is SheetStoreReadyState) {
      await _editSheet(
        state,
        () => repository.runStep(
          state.sheet.id,
          stepId,
          settingValue: settingValue,
        ),
      );
    }
  }

  Future<void> restoreVersion(int versionId) async {
    final state = store.state;

    if (state is SheetStoreReadyState &&
        state.sheet.history?.current != versionId) {
      await _editSheet(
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
      await _editSheet(state, () => repository.transcribeDrums(state.sheet.id));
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

  void skipBars(int barCount) {
    final state = switch (store.state) {
      final SheetStoreReadyState ready => ready,
      _ => null,
    };

    if (state == null) {
      return;
    }

    final seconds = playerController.store.state.position.inMicroseconds / 1e6;
    final targetSeconds = state.sheet.timing.barStartFrom(seconds, barCount);

    playerController.seek(
      Duration(
        microseconds: (targetSeconds.clamp(0, double.infinity) * 1e6).round(),
      ),
    );
  }

  /// Plays the parts at [bpm], within [minPlaybackBpm] to [maxPlaybackBpm].
  Future<void> setTempo(int bpm) async {
    final timing = _timing;

    if (timing == null) {
      return;
    }

    await playerController.setSpeed(
      timing.speedFor(bpm.clamp(minPlaybackBpm, maxPlaybackBpm)),
    );
  }

  /// Sets the tempo from [typed], ignoring anything but a whole number.
  Future<void> setTypedTempo(String typed) async {
    if (int.tryParse(typed.trim()) case final bpm?) {
      await setTempo(bpm);
    }
  }

  Future<void> nudgeTempo(int bpmChange) async {
    final timing = _timing;

    if (timing != null) {
      await setTempo(
        timing.bpmAt(playerController.store.state.speed) + bpmChange,
      );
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

    final saving = repository.setInstrument(
      SetInstrumentParamsEntity(
        jobId: state.sheet.id,
        partId: partId,
        program: program,
      ),
    );

    await playerController.setProgram(partId, program);
    final result = await saving;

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

  void setNoteNames(bool isOn) =>
      _updateView((s) => s.copyWith(noteNames: isOn));

  void setNaming(NoteNamingEnum naming) =>
      _updateView((s) => s.copyWith(naming: naming));

  void setFollow(bool isOn) => _updateView((s) => s.copyWith(follow: isOn));

  void setHorizontal(bool isOn) =>
      _updateView((s) => s.copyWith(horizontal: isOn));

  void setWidth(SheetWidthEnum width) =>
      _updateView((s) => s.copyWith(width: width));

  void zoomIn() => _updateView((s) => s.copyWith(zoomIndex: s.zoomIndex + 1));

  void zoomOut() => _updateView((s) => s.copyWith(zoomIndex: s.zoomIndex - 1));

  void resetZoom() => _updateView(
    (s) => s.copyWith(zoomIndex: SheetViewStoreState.defaultZoomIndex),
  );

  void setHideMuted(bool isOn) =>
      _updateView((s) => s.copyWith(hideMuted: isOn));

  void setHideDisabled(bool isOn) =>
      _updateView((s) => s.copyWith(hideDisabled: isOn));

  void setShown(String partId, {required bool isShown}) => _updateView(
    (s) => s.copyWith(
      hiddenParts: isShown
          ? ({...s.hiddenParts}..remove(partId))
          : {...s.hiddenParts, partId},
    ),
  );

  Future<void> _editSheet(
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

    await _showSheet(result.success, steps: state.steps, position: position);
  }

  Future<void> _showSheet(
    SheetEntity sheet, {
    required List<StepEntity> steps,
    Duration? position,
  }) async {
    store.state = SheetStoreState.ready(
      sheet,
      steps: steps,
      selection: {for (final part in sheet.includedParts) part.id},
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
    final mutedTracks = playerController.store.state.tracks.where(
      (track) => track.source == TrackSourceEnum.off && track.hasSynth,
    );
    final mutedParts = {for (final track in mutedTracks) track.id};

    _updateView((s) => s.copyWith(mutedParts: mutedParts));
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
