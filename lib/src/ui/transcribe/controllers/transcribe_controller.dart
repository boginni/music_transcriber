import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/transcription/detected_instrument_entity.dart';
import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/entities/transcription/separation_mode.dart';
import '../../../domain/dto/entities/transcription/sheet_entity.dart';
import '../../../domain/dto/params/transcription/transcription_params_entity.dart';
import '../../../domain/repositories/device_runtime_repository.dart';
import '../../../domain/repositories/transcription_repository.dart';
import 'library_controller.dart';
import 'player_controller.dart';
import 'player_store.dart';
import 'server_status_controller.dart';
import 'sheet_options_store.dart';
import 'transcribe_options_store.dart';
import 'transcribe_store.dart';

/// Recording -> sheet music: transcribing, reopening saved ones, choosing
/// what goes on the sheet. Playback, the library and the server's live
/// status have their own controllers.
///
/// With [SeparationMode.instruments] transcribing takes two steps: the
/// server finds the instruments (seconds), the user chooses which to isolate
/// ([TranscribeChoosingState]), then only those are isolated and transcribed.
class TranscribeController {
  final TranscribeStore store;
  final TranscribeOptionsStore optionsStore;
  final SheetOptionsStore sheetOptionsStore;
  final LibraryController libraryController;
  final PlayerController playerController;
  final ServerStatusController statusController;
  final TranscriptionRepository repository;
  final DeviceRuntimeRepository runtimeRepository;

  const TranscribeController(
    this.repository,
    this.runtimeRepository, {
    required this.store,
    required this.optionsStore,
    required this.sheetOptionsStore,
    required this.libraryController,
    required this.playerController,
    required this.statusController,
  });

  static const audioExtensions = ['mp3', 'wav', 'flac', 'ogg', 'm4a'];

  Future<void> init() async {
    statusController.connect();
    await Future.wait([
      libraryController.init(),
      loadInstrumentHints(),
      loadSteps(),
    ]);
  }

  /// Without them (server not up yet) the clean-up bar just stays empty.
  Future<void> loadSteps() async {
    final result = await repository.getSteps();
    if (result.isSuccess) {
      sheetOptionsStore.availableSteps = result.success;
    }
  }

  /// Runs a post-processing step on the sheet's current notes: a new
  /// version (seconds), played on from the same spot.
  Future<void> runStep(String stepId) async {
    final sheet = store.sheet;
    if (sheet == null) {
      return;
    }
    await _edit(() => repository.runStep(sheet.id, stepId));
  }

  /// Makes an earlier version of the notes current.
  Future<void> restoreVersion(int versionId) async {
    final sheet = store.sheet;
    if (sheet == null || sheet.history?.current == versionId) {
      return;
    }
    await _edit(() => repository.restoreVersion(sheet.id, versionId));
  }

  /// Back to the version the current one was made from.
  Future<void> undo() async {
    final parent = store.sheet?.history?.parentOfCurrent;
    if (parent != null) {
      await restoreVersion(parent);
    }
  }

  Future<void> _edit(Future<Result<SheetEntity>> Function() run) async {
    final position = playerController.store.position;
    playerController.pause();
    store.state = TranscribeState.loadingSheet();
    _showResult(await run(), position: position);
  }

  /// Without them (server not up yet) the hints picker just stays hidden.
  Future<void> loadInstrumentHints() async {
    final result = await repository.getInstrumentHints();
    if (result.isSuccess) {
      optionsStore.availableHints = result.success;
    }
  }

  /// Picks a recording and opens it to choose the part to transcribe;
  /// [label] names the file type.
  Future<void> pickRecording(String label) async {
    final picked = await runtimeRepository.pickFile(
      label: label,
      extensions: audioExtensions,
    );
    if (picked.isFailure) {
      store.state = TranscribeState.failure(picked.failure);
      picked.failure.throwError();
    }
    final file = picked.success;
    if (file == null) {
      return;
    }
    optionsStore.file = file;
    await _open(
      file.name,
      () => repository.openRecording(OpenRecordingParamsEntity(file: file)),
      previous: store.sheet,
    );
  }

  /// Opens the shown job's recording again (no re-upload), starting from the
  /// part it transcribed, or else the last picked file.
  Future<void> transcribeAgain() async {
    final sheet = store.sheet;
    final file = optionsStore.file;
    if (sheet != null) {
      await _open(
        sheet.title,
        () => repository.openJobRecording(sheet.id),
        previous: sheet,
        clip: sheet.clip,
      );
    } else if (file != null) {
      await _open(
        file.name,
        () => repository.openRecording(OpenRecordingParamsEntity(file: file)),
      );
    }
  }

  bool get canTranscribeAgain =>
      store.sheet != null || optionsStore.file != null;

  Future<void> _open(
    String title,
    Future<Result<RecordingEntity>> Function() run, {
    SheetEntity? previous,
    ClipEntity? clip,
  }) async {
    playerController.pause();
    store.state = TranscribeState.opening(title);
    final result = await run();
    if (result.isFailure) {
      store.state = TranscribeState.failure(result.failure);
      result.failure.throwError();
    }
    final recording = result.success;
    store.state = TranscribeState.clipping(
      ClipChoice(recording, clip ?? recording.whole, previous: previous),
    );
    await playerController.loadRecording(recording.url);
  }

  /// Back to the sheet shown before (or the welcome page).
  void cancel() {
    final previous = switch (store.state) {
      TranscribeClippingState(:final choice) => choice.previous,
      TranscribeChoosingState(:final choice) => choice.previous,
      _ => null,
    };
    playerController.pause();
    if (previous == null) {
      store.state = TranscribeState.idle();
      playerController.unload();
    } else {
      _showResult(Result.success(previous));
    }
  }

  /// Stops the analysis / transcription running on the server; once its
  /// request comes back, the step it was started from is shown again.
  Future<void> cancelWork() async {
    final state = store.state;
    if (state is! TranscribeDetectingState &&
        state is! TranscribeTranscribingState) {
      return;
    }
    store.cancelling = true;
    final result = await repository.cancelTask();
    if (result.isFailure) {
      store.cancelling = false; // not stopped: its result still comes
    }
  }

  /// When the work came back after [cancelWork]: shows [before] again and
  /// says so. Work that finished before the cancel reached it is kept.
  bool _cancelled(Result<Object?> result, {required TranscribeState before}) {
    if (!store.cancelling) {
      return false;
    }
    store.cancelling = false;
    if (result.isSuccess) {
      return false;
    }
    store.state = before;
    return true;
  }

  /// Analyzes [clip] of the recording being clipped (seconds): its
  /// instruments, style and the recommended way to transcribe it, for the
  /// user to confirm ([transcribeChosen]).
  Future<void> analyzeClip(ClipEntity clip) async {
    final state = store.state;
    if (state is! TranscribeClippingState) {
      return;
    }
    final choice = ClipChoice(
      state.choice.recording,
      clip,
      previous: state.choice.previous,
    );
    playerController.pause();
    store.state = TranscribeState.detecting(choice.recording.title);
    final result = await repository.analyzeClip(
      AnalyzeClipParamsEntity(
        recordingId: choice.recording.id,
        clip: choice.clip,
      ),
    );
    if (_cancelled(result, before: TranscribeState.clipping(choice))) {
      return;
    }
    if (result.isFailure) {
      store.state = TranscribeState.failure(result.failure);
      result.failure.throwError();
    }
    final detection = _withHints(result.success);
    final recommended = detection.recommended;
    final hints = optionsStore.hintsApply ? optionsStore.hints : <String>{};
    store.state = TranscribeState.choosing(
      choice,
      detection,
      // Isolating first: the recommendation is starred, one tap away.
      separation: SeparationMode.instruments,
      // Instruments the user named win over the recommendation.
      initial: hints.isNotEmpty
          ? {...hints, ...detection.suggested.where((id) => id == 'drums')}
          : recommended?.instruments.toSet() ?? detection.suggested,
    );
  }

  /// Transcribes [clip] right away with the engine hearing the raw mix: no
  /// analysis, the instruments named in the options bar (if any) are used.
  /// The raw recording becomes the options bar's choice too.
  Future<void> transcribeRaw(ClipEntity clip) async {
    final state = store.state;
    if (state is! TranscribeClippingState) {
      return;
    }
    optionsStore.separation = SeparationMode.none;
    await _transcribeClip(
      ClipChoice(state.choice.recording, clip, previous: state.choice.previous),
      optionsStore.options(simplify: sheetOptionsStore.simplify),
    );
  }

  /// The detection plus the instruments the user named that it missed, so
  /// they can still be chosen.
  InstrumentDetectionEntity _withHints(InstrumentDetectionEntity detection) {
    if (!optionsStore.hintsApply) {
      return detection;
    }
    final found = {for (final i in detection.instruments) i.id};
    final missed = [
      for (final h in optionsStore.availableHints)
        if (optionsStore.hints.contains(h.id) && !found.contains(h.id))
          DetectedInstrumentEntity(id: h.id, name: h.name, share: 0),
    ];
    if (missed.isEmpty) {
      return detection;
    }
    return InstrumentDetectionEntity(
      id: detection.id,
      title: detection.title,
      duration: detection.duration,
      instruments: [...detection.instruments, ...missed],
      estimate: detection.estimate,
      style: detection.style,
      recommended: detection.recommended,
    );
  }

  /// Transcribes the analyzed part with [separation]: the [chosen]
  /// instruments are isolated, or named to the engine on the raw recording.
  /// [separation] becomes the options bar's too.
  Future<void> transcribeChosen(
    Set<String> chosen,
    SeparationMode separation,
  ) async {
    final state = store.state;
    if (state is! TranscribeChoosingState) {
      return;
    }
    optionsStore.separation = separation;
    final options = optionsStore.options(simplify: sheetOptionsStore.simplify);
    await _transcribeClip(
      state.choice,
      options.withHints(_inDetectionOrder(chosen, state.detection)),
    );
  }

  /// [chosen] most present first (as detected), then any not detected.
  static List<String> _inDetectionOrder(
    Set<String> chosen,
    InstrumentDetectionEntity detection,
  ) {
    final detected = [
      for (final i in detection.instruments)
        if (chosen.contains(i.id)) i.id,
    ];
    return [...detected, ...chosen.where((id) => !detected.contains(id))];
  }

  /// Back from choosing instruments to choosing the part.
  void backToClip() {
    final state = store.state;
    if (state is TranscribeChoosingState) {
      store.state = TranscribeState.clipping(state.choice);
    }
  }

  Future<void> _transcribeClip(
    ClipChoice choice,
    TranscriptionOptionsEntity options,
  ) async {
    final before = store.state; // choosing, or the part (raw)
    playerController.pause();
    store.state = TranscribeState.transcribing(
      choice.recording.title,
      options,
    );
    final result = await repository.transcribeClip(
      TranscribeClipParamsEntity(
        recordingId: choice.recording.id,
        clip: choice.clip,
        options: options,
      ),
    );
    if (_cancelled(result, before: before)) {
      return;
    }
    if (result.isSuccess) {
      unawaited(libraryController.load()); // it's in the library now
    }
    _showResult(result);
  }

  /// Reopens a saved transcription (no AI: instant).
  Future<void> open(String jobId) async {
    playerController.pause();
    store.state = TranscribeState.loadingSheet();
    _showResult(await repository.openJob(jobId));
  }

  /// Rebuilds the sheet with the chosen parts / simplify (no AI: seconds),
  /// playing on from the same spot.
  Future<void> rescore() async {
    final sheet = store.sheet;
    final parts = sheetOptionsStore.orderedSelection;
    if (sheet == null || parts.isEmpty) {
      return;
    }
    final position = playerController.store.position;
    playerController.pause();
    store.state = TranscribeState.loadingSheet();
    _showResult(
      await repository.rescore(
        RescoreParamsEntity(
          jobId: sheet.id,
          partIds: parts,
          simplify: sheetOptionsStore.simplify,
        ),
      ),
      position: position,
    );
  }

  void _showResult(Result<SheetEntity> result, {Duration? position}) {
    if (result.isFailure) {
      store.state = TranscribeState.failure(result.failure);
      result.failure.throwError();
    }
    final sheet = result.success;
    sheetOptionsStore.reset(sheet);
    store.state = TranscribeState.ready(sheet);
    unawaited(playerController.load(sheet, position: position));
  }

  /// Deletes a saved transcription; closes it if it is the one shown.
  Future<void> delete(String jobId) async {
    if (store.sheet?.id == jobId) {
      playerController.pause();
      store.state = TranscribeState.idle();
    }
    await libraryController.delete(jobId);
  }

  /// Plays a part with another instrument; the server remembers the choice
  /// for when the job is reopened.
  Future<void> setInstrument(MixTrack track, int program) async {
    final sheet = store.sheet;
    if (sheet != null) {
      unawaited(
        repository.setInstrument(
          SetInstrumentParamsEntity(
            jobId: sheet.id,
            partId: track.id,
            program: program,
          ),
        ),
      );
    }
    await playerController.setProgram(track, program);
  }

  /// Opens a recording (e.g. a skipped part) in the system's player.
  Future<void> listenExternally(String url) async {
    final result = await runtimeRepository.openExternally(url);
    if (result.isFailure) {
      result.failure.throwError();
    }
  }

  void dispose() {
    playerController.dispose();
    statusController.dispose();
  }
}
