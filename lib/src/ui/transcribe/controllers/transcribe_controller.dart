import 'dart:async';

import 'package:error_handler_with_result/error_handler_with_result.dart';

import '../../../domain/dto/entities/transcription/detected_instrument_entity.dart';
import '../../../domain/dto/entities/transcription/instrument_detection_entity.dart';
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
    await Future.wait([libraryController.init(), loadInstrumentHints()]);
  }

  /// Without them (server not up yet) the hints picker just stays hidden.
  Future<void> loadInstrumentHints() async {
    final result = await repository.getInstrumentHints();
    if (result.isSuccess) {
      optionsStore.availableHints = result.success;
    }
  }

  /// Picks a recording and transcribes it; [label] names the file type.
  Future<void> pickAndTranscribe(String label) async {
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

    final options = optionsStore.options(simplify: sheetOptionsStore.simplify);
    if (options.separation == SeparationMode.instruments) {
      return _detect(
        file.name,
        () => repository.detectFile(DetectFileParamsEntity(file: file)),
      );
    }
    await _transcribe(
      file.name,
      options,
      () => repository.transcribeFile(
        TranscribeFileParamsEntity(file: file, options: options),
      ),
    );
  }

  /// Transcribes the shown job's recording again with the current options
  /// (no re-upload), or else the last picked file.
  Future<void> transcribeAgain() async {
    final options = optionsStore.options(simplify: sheetOptionsStore.simplify);
    final sheet = store.sheet;
    final file = optionsStore.file;
    if (options.separation == SeparationMode.instruments) {
      if (sheet != null) {
        return _detect(
          sheet.title,
          () => repository.detectAgain(sheet.id),
          previous: sheet,
        );
      } else if (file != null) {
        return _detect(
          file.name,
          () => repository.detectFile(DetectFileParamsEntity(file: file)),
        );
      }
      return;
    }
    if (sheet != null) {
      await _transcribe(
        sheet.title,
        options,
        () => repository.transcribeAgain(
          TranscribeAgainParamsEntity(jobId: sheet.id, options: options),
        ),
      );
    } else if (file != null) {
      await _transcribe(
        file.name,
        options,
        () => repository.transcribeFile(
          TranscribeFileParamsEntity(file: file, options: options),
        ),
      );
    }
  }

  Future<void> _detect(
    String title,
    Future<Result<InstrumentDetectionEntity>> Function() run, {
    SheetEntity? previous,
  }) async {
    playerController.pause();
    store.state = TranscribeState.detecting(title);
    final result = await run();
    if (result.isFailure) {
      store.state = TranscribeState.failure(result.failure);
      result.failure.throwError();
    }
    final detection = _withHints(result.success);
    final hints = optionsStore.hintsApply ? optionsStore.hints : <String>{};
    store.state = TranscribeState.choosing(
      detection,
      // Instruments the user named win over the detector's suggestion.
      initial: hints.isNotEmpty
          ? {...hints, ...detection.suggested.where((id) => id == 'drums')}
          : detection.suggested,
      previous: previous,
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
    );
  }

  /// Isolates and transcribes the [chosen] instruments of the detection
  /// being chosen from.
  Future<void> transcribeChosen(Set<String> chosen) async {
    final state = store.state;
    if (state is! TranscribeChoosingState) {
      return;
    }
    final detection = state.detection;
    final options = optionsStore.options(simplify: sheetOptionsStore.simplify);
    await _transcribe(
      detection.title,
      options,
      () => repository.transcribeDetection(
        TranscribeDetectionParamsEntity(
          detectionId: detection.id,
          instruments: [
            for (final i in detection.instruments)
              if (chosen.contains(i.id)) i.id,
          ],
          options: options,
        ),
      ),
    );
  }

  /// Back to the sheet shown before (or the welcome page).
  void cancelChoice() {
    final state = store.state;
    if (state is! TranscribeChoosingState) {
      return;
    }
    final previous = state.previous;
    store.state = previous == null
        ? TranscribeState.idle()
        : TranscribeState.ready(previous);
  }

  bool get canTranscribeAgain =>
      store.sheet != null || optionsStore.file != null;

  Future<void> _transcribe(
    String title,
    TranscriptionOptionsEntity options,
    Future<Result<SheetEntity>> Function() run,
  ) async {
    playerController.pause();
    store.state = TranscribeState.transcribing(title, options);
    final result = await run();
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
