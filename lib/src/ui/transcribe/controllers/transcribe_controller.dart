import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/transcription/label_mode.dart';
import '../../../domain/dto/entities/transcription/detected_instrument_entity.dart';
import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
import '../../../domain/dto/entities/transcription/project_entity.dart';
import '../../../domain/dto/entities/transcription/recording_entity.dart';
import '../../../domain/dto/entities/transcription/transcription_job_entity.dart';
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

/// Projects -> sheet music: a project is one recording; the user selects
/// parts of it (clips), analyzes and transcribes them as often as they like,
/// and reopens, renames or deletes any of that. Playback, the projects list
/// and the server's live status have their own controllers.
///
/// Analyzing a clip (seconds) finds its instruments and recommends how to
/// transcribe it; the user confirms or changes that
/// ([TranscribeChoosingState]), then only the chosen instruments are
/// isolated and transcribed.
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

  // ------------------------------------------------------------- projects

  /// Picks a recording and makes it a new project, opened; [label] names
  /// the file type.
  Future<void> createProject(String label) async {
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
    playerController.pause();
    store.state = TranscribeState.opening(file.name);
    final result = await repository.createProject(
      CreateProjectParamsEntity(file: file),
    );
    if (result.isFailure) {
      store.state = TranscribeState.failure(result.failure);
      result.failure.throwError();
    }
    unawaited(libraryController.load());
    await _showProject(result.success, result.success.recording.whole);
  }

  /// Opens a project, [select]ing a part of its recording (by default the
  /// whole of it).
  Future<void> openProject(String projectId, {ClipEntity? select}) async {
    playerController.pause();
    store.state = TranscribeState.opening('');
    final result = await repository.getProject(projectId);
    if (result.isFailure) {
      store.state = TranscribeState.failure(result.failure);
      result.failure.throwError();
    }
    await _showProject(
      result.success,
      select ?? result.success.recording.whole,
    );
  }

  /// Back to the shown sheet's project, its clip selected.
  Future<void> backToProject() async {
    final sheet = store.sheet;
    if (sheet?.projectId case final projectId?) {
      await openProject(projectId, select: sheet!.clip);
    }
  }

  Future<void> _showProject(ProjectEntity project, ClipEntity select) async {
    store.state = TranscribeState.project(ClipChoice(project, select));
    await playerController.loadRecording(project.url);
  }

  /// The open project again from the server (after a change), the same part
  /// selected.
  Future<void> _reloadProject() async {
    final choice = _choice;
    if (choice == null) {
      return;
    }
    final result = await repository.getProject(choice.project.id);
    if (result.isFailure) {
      result.failure.throwError();
    }
    if (_choice?.project.id == choice.project.id) {
      store.state = TranscribeState.project(
        ClipChoice(result.success, _choice!.clip),
      );
    }
    unawaited(libraryController.load()); // its counts changed
  }

  /// The project shown, and the part selected.
  ClipChoice? get _choice => switch (store.state) {
    TranscribeProjectState(:final choice) => choice,
    _ => null,
  };

  /// Selects [clip] on the open project's waveform.
  void selectClip(ClipEntity clip) {
    final choice = _choice;
    if (choice != null) {
      playerController.pause();
      store.state = TranscribeState.project(ClipChoice(choice.project, clip));
    }
  }

  Future<void> _change(Future<Result<Object?>> Function() run) async {
    final result = await run();
    if (result.isFailure) {
      result.failure.throwError();
    }
    await _reloadProject();
  }

  Future<void> renameProject(String title) async {
    final choice = _choice;
    if (choice != null && title.trim().isNotEmpty) {
      await _change(() => repository.renameProject(choice.project.id, title));
    }
  }

  /// Deletes the open project with everything in it; back to the projects.
  Future<void> deleteProject() async {
    final choice = _choice;
    if (choice == null) {
      return;
    }
    playerController.pause();
    playerController.unload();
    store.state = TranscribeState.idle();
    await libraryController.delete(choice.project.id);
  }

  Future<void> renameClip(ProjectClipEntity clip, String name) async {
    final choice = _choice;
    if (choice != null) {
      await _change(
        () => repository.renameClip(choice.project.id, clip.id, name),
      );
    }
  }

  /// Deletes a clip with its analyses and transcriptions.
  Future<void> deleteClip(ProjectClipEntity clip) async {
    final choice = _choice;
    if (choice != null) {
      await _change(() => repository.deleteClip(choice.project.id, clip.id));
    }
  }

  Future<void> renameAnalysis(AnalysisSummaryEntity analysis, String name) =>
      _projectChange(
        (projectId) => repository.renameAnalysis(projectId, analysis.id, name),
      );

  Future<void> deleteAnalysis(AnalysisSummaryEntity analysis) => _projectChange(
    (projectId) => repository.deleteAnalysis(projectId, analysis.id),
  );

  Future<void> renameTranscription(TranscriptionJobEntity job, String name) =>
      _projectChange((_) => repository.renameJob(job.id, name));

  Future<void> deleteTranscription(TranscriptionJobEntity job) =>
      _projectChange((_) => repository.deleteJob(job.id));

  Future<void> _projectChange(
    Future<Result<Object?>> Function(String projectId) run,
  ) async {
    final choice = _choice;
    if (choice != null) {
      await _change(() => run(choice.project.id));
    }
  }

  /// Back to the projects.
  void close() {
    playerController.pause();
    playerController.unload();
    store.state = TranscribeState.idle();
    unawaited(libraryController.load());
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

  /// [range] of the open project as a clip (the existing one for the same
  /// part); null after a failure (shown).
  Future<ProjectClipEntity?> _clipFor(
    ClipChoice choice,
    ClipEntity range,
  ) async {
    final result = await repository.addClip(
      AddClipParamsEntity(projectId: choice.project.id, clip: range),
    );
    if (result.isFailure) {
      store.state = TranscribeState.failure(result.failure);
      result.failure.throwError();
    }
    return result.success;
  }

  /// Analyzes [range] of the open project (seconds): its instruments, style
  /// and the recommended way to transcribe it, saved with the project, for
  /// the user to confirm ([transcribeChosen]).
  Future<void> analyzeClip(ClipEntity range) async {
    final previous = _choice;
    if (previous == null) {
      return;
    }
    playerController.pause();
    final choice = ClipChoice(previous.project, range);
    store.state = TranscribeState.detecting(choice.project.title);
    final clip = await _clipFor(choice, range);
    if (clip == null) {
      return;
    }
    final result = await repository.analyzeClip(
      AnalyzeClipParamsEntity(
        projectId: choice.project.id,
        clipId: clip.id,
        detector: optionsStore.detector,
      ),
    );
    if (_cancelled(result, before: TranscribeState.project(choice))) {
      return;
    }
    if (result.isFailure) {
      store.state = TranscribeState.failure(result.failure);
      result.failure.throwError();
    }
    _choose(choice, clip, result.success);
  }

  /// Opens a saved analysis to transcribe from it.
  Future<void> openAnalysis(AnalysisSummaryEntity analysis) async {
    final previous = _choice;
    final clip = previous?.project.clip(analysis.clipId);
    if (previous == null || clip == null) {
      return;
    }
    playerController.pause();
    final result = await repository.getAnalysis(
      previous.project.id,
      analysis.id,
    );
    if (result.isFailure) {
      result.failure.throwError();
    }
    _choose(ClipChoice(previous.project, clip), clip, result.success);
  }

  void _choose(
    ClipChoice choice,
    ProjectClipEntity clip,
    InstrumentDetectionEntity found,
  ) {
    final detection = _withHints(found);
    final recommended = detection.recommended;
    final hints = optionsStore.hintsApply ? optionsStore.hints : <String>{};
    store.state = TranscribeState.choosing(
      choice,
      clip,
      detection,
      // Isolating first: the recommendation is starred, one tap away.
      separation: SeparationMode.instruments,
      // Instruments the user named win over the recommendation.
      initial: hints.isNotEmpty
          ? {...hints, ...detection.suggested.where((id) => id == 'drums')}
          : recommended?.instruments.toSet() ?? detection.suggested,
    );
  }

  /// Transcribes [range] of the open project right away with the engine
  /// hearing the raw mix: no analysis, the instruments named in the options
  /// bar (if any) are used. The raw recording becomes the options bar's
  /// choice too.
  Future<void> transcribeRaw(ClipEntity range) async {
    final previous = _choice;
    if (previous == null) {
      return;
    }
    optionsStore.separation = SeparationMode.none;
    final choice = ClipChoice(previous.project, range);
    final options = optionsStore.options(simplify: sheetOptionsStore.simplify);
    store.state = TranscribeState.transcribing(choice.project.title, options);
    final clip = await _clipFor(choice, range);
    if (clip != null) {
      await _transcribeClip(
        choice,
        clip,
        options,
        before: TranscribeState.project(choice),
      );
    }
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

  /// Transcribes the analyzed clip with [separation]: the [chosen]
  /// instruments are isolated, or named to the engine on the raw recording.
  /// [separation] becomes the options bar's too.
  Future<void> transcribeChosen(
    Set<String> chosen,
    SeparationMode separation, {
    Map<String, LabelMode> labels = const {},
  }) async {
    final state = store.state;
    if (state is! TranscribeChoosingState) {
      return;
    }
    optionsStore.separation = separation;
    final options = optionsStore.options(simplify: sheetOptionsStore.simplify);
    await _transcribeClip(
      state.choice,
      state.clip,
      options.withHints(
        _inDetectionOrder(chosen, state.detection),
        labels: separation == SeparationMode.instruments ? labels : const {},
      ),
      analysisId: state.detection.id,
      before: state,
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

  /// Back from choosing instruments to the project, the clip selected.
  void backToClip() {
    final state = store.state;
    if (state is TranscribeChoosingState) {
      store.state = TranscribeState.project(state.choice);
    }
  }

  /// A new transcription of [clip]; on cancel, [before] is shown again.
  Future<void> _transcribeClip(
    ClipChoice choice,
    ProjectClipEntity clip,
    TranscriptionOptionsEntity options, {
    required TranscribeState before,
    String? analysisId,
  }) async {
    playerController.pause();
    store.state = TranscribeState.transcribing(choice.project.title, options);
    final result = await repository.transcribeClip(
      TranscribeClipParamsEntity(
        projectId: choice.project.id,
        clipId: clip.id,
        options: options,
        analysisId: analysisId,
      ),
    );
    if (_cancelled(result, before: before)) {
      return;
    }
    if (result.isSuccess) {
      unawaited(libraryController.load()); // its counts changed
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
